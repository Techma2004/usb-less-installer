# Linux Mint 27 Cinnamon on the internal disk (UEFI)

**Status:** the installer started copying on a 500 GB laptop. The finished system was not confirmed.
Do not use Mint 27's "Erase disk" on a Legacy BIOS PC: it writes a GPT disk.

## 1. Partitions

As in [guide 01](01-kubuntu-uefi.md), with partition 3 labelled `LINUX-MINT` and
partition 4 (10 GiB) formatted **FAT32**, labelled `MINT-SETUP`, flags `boot, esp`.

## 2. Copy the installer

Mount the ISO and partition 4, then copy. (These two commands were rebuilt after the fact.
Messages about symbolic links are expected on FAT32.)

```bash
sudo mkdir -p /mnt/iso /mnt/setup
```
```bash
sudo mount /dev/sdX4 /mnt/setup
```
```bash
sudo mount -o loop,ro ~/Downloads/linuxmint-27-cinnamon-64bit.iso /mnt/iso
```
```bash
sudo cp -r /mnt/iso/. /mnt/setup/
```
```bash
sync && sudo umount /mnt/iso /mnt/setup
```

Boot the internal disk and start **Install Linux Mint**.

## 3. If the partition list is empty

Mint 27's installer hides the disk it booted from. Fix it inside the live session.
**Run each line by itself.**

```bash
sudo sed -i 's/if device == live_device:/if False:/' /usr/lib/live-installer/partitioning.py
```
```bash
grep -n "if False:" /usr/lib/live-installer/partitioning.py
```

The second command must print one line. Close the installer and open it again.

If the file got damaged, restore it and repeat:

```bash
sudo cp /rofs/usr/lib/live-installer/partitioning.py /usr/lib/live-installer/partitioning.py
```

![The empty partition list](img/mint-empty-list.jpg)
*The empty partition list*

![The disk is there: the live system is mounted from partition 4 (/cdrom)](img/mint-lsblk.jpg)
*The disk is there: the live system is mounted from partition 4 (/cdrom)*

![Restoring the file, applying the fix and checking it](img/mint-fix.jpg)
*Restoring the file, applying the fix and checking it*

## 4. Install

Assign the partitions by hand. The Summary should read:

- Install bootloader on `/dev/sdX`
- Format `/dev/sdX3` as ext4, mount as `/`
- Mount `/dev/sdX1` as `/boot/efi`
- Mount `/dev/sdX2` as swap
- Swapfile off
- Partition 4 not listed

![Boot loader on the whole disk, swapfile off](img/mint-bootloader.jpg)
*Boot loader on the whole disk, swapfile off*

![Summary screen (names blurred)](img/mint-summary.jpg)
*Summary screen (names blurred)*

## Other option: start the ISO from an external Debian drive (not yet booted)

This built the menu entry successfully but was never booted.

```bash
sudo cp ~/Downloads/linuxmint-27-cinnamon-64bit.iso /mint.iso && sudo mount -o loop,ro /mint.iso /mnt && ls /mnt/casper
```

`casper` should contain `vmlinuz` and `initrd.lz`. Then:

```bash
sudo tee -a /etc/grub.d/40_custom > /dev/null <<'END'
menuentry "Mint 27 installer" {
  search --no-floppy --file --set=root /mint.iso
  loopback loop /mint.iso
  linux (loop)/casper/vmlinuz boot=casper iso-scan/filename=/mint.iso toram ---
  initrd (loop)/casper/initrd.lz
}
END
```
```bash
sudo update-grub
```
