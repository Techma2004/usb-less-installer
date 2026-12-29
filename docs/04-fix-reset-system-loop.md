# Fix a "Reset System" reboot loop on a Legacy Windows + Mint PC

**Symptom:** after installing, the screen shows "Reset System", flickers and restarts forever.
F9/F10 still work. Nothing is necessarily erased.

**Likely cause:** Linux's UEFI fallback helper running on an old laptop whose Windows uses Legacy boot.

You need another Linux drive (here: Debian on an external disk).

## 1. Boot the other drive on the broken PC

F9 → USB drive. If only the internal disk is listed: F10 → boot options → turn on USB boot and
set Boot Mode to **UEFI Hybrid (With CSM)** for now.

![Legacy mode: only the internal disk is offered](img/boot-options.jpg)
*Legacy mode: only the internal disk is offered*

## 2. Look before changing anything

```bash
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT,MODEL
```
```bash
sudo fdisk -l /dev/sdX
```

On the PC repaired here:

| Partition | Content |
|---|---|
| sda1 | 50 MB NTFS, Windows System Reserved |
| sda2 | 197.5 GB NTFS, `C:` |
| sda3 | 516 MB Windows recovery |
| sda5 | 513 MB EFI |
| sda6 | 99.5 GB ext4, Mint |

`Disklabel type: dos` means Legacy-style partitioning.

## 3. Back up the boot sector

```bash
sudo dd if=/dev/sdX of=$HOME/pc-mbr.bak bs=512 count=1
```

## 4. Reinstall GRUB for Legacy

Replace `sdX6` with the Mint partition and `sdX` with the disk.

```bash
sudo mount /dev/sdX6 /mnt
```
```bash
for d in dev proc sys run; do sudo mount --rbind /$d /mnt/$d; sudo mount --make-rslave /mnt/$d; done
```
```bash
sudo chroot /mnt grub-install --target=i386-pc /dev/sdX
```

It must end with **No error reported**. Stop if it does not.

```bash
sudo chroot /mnt update-grub
```

## 5. Mark the Windows boot partition active

`1` is the System Reserved partition number.

```bash
sudo sfdisk --activate /dev/sdX 1
```

A "Device or resource busy" warning here was harmless.

## 6. Switch back

```bash
sudo poweroff
```

Unplug the external drive, F10 → Boot Mode **Legacy**, save.

## 7. In the installed Mint

```bash
sudo update-grub
```

Look for **Found Windows 10**. If Mint starts with no menu:

```bash
printf 'GRUB_TIMEOUT_STYLE=menu\nGRUB_TIMEOUT=15\n' | sudo tee /etc/default/grub.d/99_menu.cfg
```
```bash
sudo update-grub && sudo reboot
```

![Windows 10 detected (names blurred)](img/update-grub.jpg)
*Windows 10 detected (names blurred)*
