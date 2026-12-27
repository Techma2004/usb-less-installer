#!/usr/bin/env bash
# USB-less Linux setup: boot an installer from an internal disk, then tune the new system.
# Experimental. x86_64 UEFI only, Secure Boot off. Option 1 ERASES the chosen disk.
#   bash linux-setup.sh --install   add it to your app menu
#   bash linux-setup.sh             open the menu
set -euo pipefail

pause() { read -rp "Press Enter to close." || true; }
die()  { echo "ERROR: $*" >&2; exit 1; }
say()  { echo; echo "==> $*"; }
pkg() { # install packages with whichever package manager exists
  if command -v apt-get >/dev/null; then sudo apt-get install -y "$@"
  elif command -v dnf >/dev/null; then sudo dnf install -y "$@"
  elif command -v pacman >/dev/null; then sudo pacman -S --needed --noconfirm "$@"
  elif command -v zypper >/dev/null; then sudo zypper --non-interactive install "$@"
  else die "No supported package manager. Install by hand: $*"
  fi
}
# Pick a package name: by_pm <apt> <dnf> <pacman> <zypper>
by_pm() {
  if command -v apt-get >/dev/null; then echo "$1"
  elif command -v dnf >/dev/null; then echo "$2"
  elif command -v pacman >/dev/null; then echo "$3"
  else echo "$4"
  fi
}
has() { command -v "$1" >/dev/null || [ -x "/usr/sbin/$1" ]; }
need() { has "$1" || pkg "$2"; } # need <command> <package>

# Partition names: /dev/sda1, but /dev/nvme0n1p1
part() { case "$1" in *[0-9]) echo "${1}p$2" ;; *) echo "$1$2" ;; esac; }

# Physical disk(s) underneath a block device
disks_of() { lsblk -nrspo NAME,TYPE "$1" | awk '$2=="disk"{print $1}'; }

# GPT layout for a disk of <MiB> with an installer partition of <MiB> at the end
layout() {
  local root=$(( $1 - 1024 - 8192 - $2 - 4 ))
  cat <<EOF
label: gpt
size=1024MiB, type=U, name=EFI
size=8192MiB, type=S, name=SWAP
size=${root}MiB, type=L, name=LINUX
size=${2}MiB, type=L, name=USBLESS
EOF
}

# How to boot a mounted ISO:
#   casper   Ubuntu family: copy the files. This is the method tested on real hardware.
#   rawgrub  Others with a GRUB config: write the image to the partition (experimental).
method_for() {
  if [ -d "$1/casper" ] && [ -d "$1/EFI" ]; then echo casper
  elif grub_config "$1" >/dev/null; then echo rawgrub
  else return 1
  fi
}

# First GRUB config found in a mounted ISO
grub_config() {
  local f
  for f in /boot/grub/grub.cfg /boot/grub2/grub.cfg /EFI/BOOT/grub.cfg /EFI/boot/grub.cfg; do
    if [ -f "$1$f" ]; then echo "$f"; return 0; fi
  done
  return 1
}

# Tiny GRUB config that hands over to the one on the installer partition
stub() { # stub <iso-filesystem-uuid> <config-path>
  cat <<EOF
insmod part_gpt
insmod iso9660
search --no-floppy --fs-uuid --set=root $1
configfile (\$root)$2
EOF
}

# Build a self-contained UEFI loader: build_loader <stub-file> <output.efi>
build_loader() {
  local mk=grub-mkstandalone
  has "$mk" || mk=grub2-mkstandalone
  "$mk" -O x86_64-efi -o "$2" "boot/grub/grub.cfg=$1"
}

prepare_drive() {
  local src own disk iso isosrc answer mib isomib uuid="" cfg="" method p
  [ "$(uname -m)" = x86_64 ] || die "Only x86_64 PCs are supported."
  [ -d /sys/firmware/efi ] || die "This system is not booted in UEFI mode."
  need sfdisk "$(by_pm fdisk util-linux util-linux util-linux)"
  need mkfs.vfat dosfstools; need mkfs.ext4 e2fsprogs
  src=$(findmnt -no SOURCE /); src=${src%%\[*}
  own=$(disks_of "$src")
  [ -n "$own" ] || die "Cannot tell which disk you are running from. Stopping."

  read -rep "Path to the Linux ISO: " -i "$HOME/Downloads/" iso
  [ -f "$iso" ] || die "ISO not found: $iso"
  [ "$(sudo blkid -o value -s TYPE "$iso")" = iso9660 ] || die "Not an ISO image."
  # Check the image before anything is erased
  tmp=$(mktemp -d) # global: the exit trap reads it
  mkdir "$tmp/iso" "$tmp/efi"
  trap 'sudo umount "$tmp/efi" "$tmp/setup" "$tmp/iso" 2>/dev/null || true; pause' EXIT
  sudo mount -o loop,ro "$iso" "$tmp/iso"
  method=$(method_for "$tmp/iso") || die "This ISO is not supported."
  if [ "$method" = rawgrub ]; then
    cfg=$(grub_config "$tmp/iso")
    uuid=$(sudo blkid -o value -s UUID "$iso")
    [ -n "$uuid" ] || die "This ISO has no filesystem UUID."
    echo "This distro uses the EXPERIMENTAL method, untested on real hardware."
  fi
  sudo umount "$tmp/iso"

  say "Compare this checksum with the one on the download page"
  sha256sum "$iso"
  read -rp "Does it match? Type yes: " answer
  [ "$answer" = yes ] || die "Cancelled. Nothing was changed."

  say "Disks you can erase (the one you are running from is hidden)"
  lsblk -dnpo NAME,SIZE,TRAN,MODEL,TYPE | awk '$NF=="disk" && $1 !~ /zram/' | grep -vwF "$own" || die "No other disk found."
  read -rp "Target disk (for example /dev/sda): " disk
  [ -b "$disk" ] && [ "$(lsblk -dnro TYPE "$disk")" = disk ] || die "Not a whole disk: $disk"
  if grep -qxF "$disk" <<<"$own"; then die "That is the disk you are running from."; fi

  isosrc=$(findmnt -no SOURCE --target "$iso"); isosrc=${isosrc%%\[*}
  if grep -qxF "$disk" <<<"$(disks_of "$isosrc")"; then die "The ISO is stored on the target disk."; fi

  mib=$(( $(sudo blockdev --getsize64 "$disk") / 1048576 ))
  isomib=$(( $(stat -c %s "$iso") / 1048576 + 64 ))
  if [ "$method" = casper ]; then # extracted files need room: 10 GiB, as tested
    isomib=$(( isomib + 2048 > 10240 ? isomib + 2048 : 10240 ))
  fi
  [ "$mib" -ge $(( isomib + 1024 + 8192 + 30720 )) ] || die "Disk is too small."

  if [ "$method" = rawgrub ]; then
    if ! has grub-mkstandalone && ! has grub2-mkstandalone; then
      pkg "$(by_pm grub-common grub2-tools-extra grub grub2)"
    fi
    if [ ! -d /usr/lib/grub/x86_64-efi ] && [ ! -d /usr/share/grub2/x86_64-efi ]; then
      pkg "$(by_pm grub-efi-amd64-bin grub2-efi-x64-modules grub grub2-x86_64-efi)"
    fi
    stub "$uuid" "$cfg" >"$tmp/stub.cfg"
    build_loader "$tmp/stub.cfg" "$tmp/BOOTX64.EFI"
  fi

  echo
  echo "EVERYTHING on $disk will be permanently erased."
  read -rp "Type  ERASE $disk  to continue: " answer
  [ "$answer" = "ERASE $disk" ] || die "Cancelled. Nothing was changed."

  say "Releasing the disk"
  for p in $(lsblk -nrpo NAME "$disk" | tail -n +2); do
    sudo swapoff "$p" 2>/dev/null || true
    if findmnt -rno TARGET -S "$p" >/dev/null; then sudo umount "$p"; fi
  done

  say "Partitioning"
  layout "$mib" "$isomib" | sudo sfdisk --wipe always --wipe-partitions always "$disk"
  sudo udevadm settle

  say "Formatting"
  sudo mkfs.vfat -F32 -n EFI "$(part "$disk" 1)"
  sudo mkswap -L SWAP "$(part "$disk" 2)"
  sudo mkfs.ext4 -F -L LINUX "$(part "$disk" 3)"

  say "Writing the installer (several minutes)"
  sudo mount "$(part "$disk" 1)" "$tmp/efi"
  if [ "$method" = casper ]; then
    # ext4, not FAT32: the system image can be larger than 4 GB
    mkdir "$tmp/setup"
    sudo mkfs.ext4 -F -L KUBUSETUP "$(part "$disk" 4)"
    sudo mount "$(part "$disk" 4)" "$tmp/setup"
    sudo mount -o loop,ro "$iso" "$tmp/iso"
    sudo cp -a "$tmp/iso/." "$tmp/setup/"
    sudo cp -r "$tmp/iso/EFI" "$tmp/efi/"
    sync
    sudo umount "$tmp/setup" "$tmp/iso"
  else
    sudo dd if="$iso" of="$(part "$disk" 4)" bs=4M conv=fsync status=progress
    sudo mkdir -p "$tmp/efi/EFI/BOOT"
    sudo cp "$tmp/BOOTX64.EFI" "$tmp/efi/EFI/BOOT/BOOTX64.EFI"
    sync
  fi
  sudo umount "$tmp/efi"

  say "Done. Shut down, unplug the drive you ran this from, and boot the target disk."
  cat <<EOF
Turn Secure Boot off. In the installer choose Manual partitioning.
Never choose "Erase disk" or "New Partition Table".
  partition 1: Format fat32, mount /boot/efi, flag boot
  partition 2: Keep, swap
  partition 3: Format ext4, mount /  (untick boot)
  partition 4: DO NOT TOUCH
Check the Summary screen before you click Install.

If you see a grub> prompt for an Ubuntu-family ISO, type:
  search --set=root --label KUBUSETUP
  configfile /boot/grub/grub.cfg
EOF
}

fix_memory() {
  say "Compressed RAM (zram)"
  [ -d /run/systemd/system ] || die "This needs a systemd-based distro."
  pkg "$(by_pm systemd-zram-generator zram-generator zram-generator zram-generator)"
  printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\nswap-priority = 100\n' |
    sudo tee /etc/systemd/zram-generator.conf >/dev/null
  sudo systemctl daemon-reload
  sudo systemctl restart systemd-zram-setup@zram0.service

  if sudo blkid -L SWAP >/dev/null; then
    grep -qE '^LABEL=SWAP[[:space:]]' /etc/fstab ||
      echo 'LABEL=SWAP none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
    sudo swapon -L SWAP 2>/dev/null || true
  fi
  swapon --show
}

fetch_theme() { # fetch_theme <repo> [installer arguments]
  local dir="$HOME/.local/src" repo=$1
  shift
  mkdir -p "$dir"
  [ -d "$dir/$repo" ] ||
    git clone --depth 1 "https://github.com/vinceliuice/$repo.git" "$dir/$repo"
  (cd "$dir/$repo" && ./install.sh "$@")
}

mac_look() {
  need git git
  pkg "$(by_pm fonts-inter rsms-inter-fonts inter-font inter-fonts)" ||
    echo "Inter font not installed; continuing."

  case "${XDG_CURRENT_DESKTOP:-}" in
    *KDE*)
      command -v kwriteconfig6 >/dev/null || die "KDE Plasma 6 is required."
      fetch_theme WhiteSur-kde
      fetch_theme WhiteSur-icon-theme
      kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
      kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
      for p in blur contrast wobblywindows; do
        kwriteconfig6 --file kwinrc --group Plugins --key "${p}Enabled" false
      done
      if command -v qdbus6 >/dev/null; then qdbus6 org.kde.KWin /KWin reconfigure || true; fi
      if command -v balooctl6 >/dev/null; then balooctl6 disable || true; fi
      cat <<EOF

Finish by hand:
  1. Desktop right-click > Add Panel > Application Menu Bar (move to top).
  2. Bottom panel: centred, fit content, floating, dodge windows.
  3. System Settings > Colours & Themes: choose WhiteSur.
  4. System Settings > Fonts: choose Inter.
EOF
      ;;
    *GNOME*)
      need sassc sassc
      fetch_theme WhiteSur-gtk-theme
      fetch_theme WhiteSur-icon-theme
      gsettings set org.gnome.desktop.wm.preferences button-layout 'close,minimize,maximize:'
      gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Light'
      gsettings set org.gnome.desktop.interface icon-theme 'WhiteSur'
      gsettings set org.gnome.desktop.interface font-name 'Inter 11' || true
      echo "Add a dock with the Dash to Dock extension."
      ;;
    *) die "The Mac look supports KDE Plasma and GNOME only." ;;
  esac
}

reclaim_space() {
  local root setup disk rn sn fstype answer
  root=$(findmnt -no SOURCE /); root=${root%%\[*}
  fstype=$(findmnt -no FSTYPE /)
  case "$fstype" in ext4|btrfs|xfs) ;; *) die "Cannot grow a $fstype filesystem." ;; esac
  [ -e "/sys/class/block/$(basename "$root")/partition" ] ||
    die "The system is not on a plain partition (encrypted or LVM). Do this by hand."
  disk=$(disks_of "$root")
  setup=$(lsblk -nrpo NAME,PARTLABEL,LABEL "$disk" |
    awk '$2=="USBLESS" || $2=="KUBUSETUP" || $3=="KUBUSETUP" {print $1; exit}')
  [ -n "$setup" ] || die "No installer partition on this disk. Nothing to do."
  rn=$(cat "/sys/class/block/$(basename "$root")/partition")
  sn=$(cat "/sys/class/block/$(basename "$setup")/partition")
  [ "$sn" -eq $(( rn + 1 )) ] || die "The installer partition is not right after the system partition."
  if findmnt -rno TARGET -S "$setup" >/dev/null; then die "Unmount $setup first."; fi

  lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$disk"
  read -rp "Delete $setup and add its space to the system? Type yes: " answer
  [ "$answer" = yes ] || die "Cancelled."

  need growpart "$(by_pm cloud-guest-utils cloud-utils-growpart cloud-guest-utils growpart)"
  sudo sfdisk --no-reread --force --delete "$disk" "$sn"
  sudo partx -d --nr "$sn" "$disk"
  sudo growpart "$disk" "$rn"
  case "$fstype" in
    ext4) sudo resize2fs "$root" ;;
    btrfs) sudo btrfs filesystem resize max / ;;
    xfs) sudo xfs_growfs / ;;
  esac
  df -h /
}

install_app() {
  local bin="$HOME/.local/bin" apps="$HOME/.local/share/applications"
  mkdir -p "$bin" "$apps"
  install -m 755 "$0" "$bin/usbless-setup"
  cat >"$apps/usbless-setup.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=USB-less Setup
Comment=Install and tune Linux without a USB stick
Exec=$bin/usbless-setup
Icon=system-software-install
Terminal=true
Categories=System;
EOF
  echo "Installed. Find 'USB-less Setup' in your app menu."
}

main() {
  [ "$(id -u)" -ne 0 ] || die "Run without sudo."
  if [ "${1:-}" = --install ]; then install_app; return; fi
  need whiptail "$(by_pm whiptail newt libnewt newt)"
  local choice
  trap pause EXIT # keep the window open so errors can be read
  choice=$(whiptail --title "USB-less Setup" --menu "What do you want to do?" 16 72 4 \
    1 "Put a Linux installer on a disk (ERASES)" \
    2 "New system: compressed RAM and swap" \
    3 "New system: Mac-like look (KDE/GNOME)" \
    4 "New system: reclaim installer space" \
    3>&1 1>&2 2>&3) || return 0
  case "$choice" in
    1) prepare_drive ;;
    2) fix_memory ;;
    3) mac_look ;;
    4) reclaim_space ;;
  esac
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then main "$@"; fi
