# Install Linux without a USB stick

Notes from real installs done on 26–30 December 2026, written so they can be repeated.

The idea: put the installer somewhere the PC can already read (a spare partition,
a Windows folder, or another Linux drive), boot it from there, then install.

## Pick a guide

| What you want | Guide | Status |
|---|---|---|
| Replace everything with Kubuntu 26.04 (UEFI) | [01](docs/01-kubuntu-uefi.md) | Worked |
| Replace everything with Linux Mint 27 (UEFI) | [02](docs/02-mint27-uefi.md) | Installer started; finish not confirmed |
| Keep Windows 10, add Mint (old Legacy BIOS PC) | [03](docs/03-windows10-mint-dualboot.md) | Worked after the repair in 04 |
| Fix a "Reset System" reboot loop | [04](docs/04-fix-reset-system-loop.md) | Worked |
| Keep Windows 11, add Mint 27 (UEFI) | [06](docs/06-windows11-uefi-dualboot.md) | Installed; theme and boot order pending |
| Zram, keyboard, boot menu look, cleanup | [05](docs/05-after-install.md) | Mostly worked; see notes |

## Before you touch any disk

1. Back up anything you need.
2. Get the owner's permission in writing before erasing a client's PC.
3. Check the disk by **size and model**: `lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT,MODEL`.
   Names like `/dev/sda` change between machines.
4. Check the boot mode: `ls /sys/firmware/efi`. If it exists you are in **UEFI**;
   "No such file or directory" means **Legacy**. Keep the same mode as the system already installed.
5. Run one command at a time. Two lines pasted as one once emptied an installer file.

`sdX` in these guides is a placeholder. Replace it with your disk.

## Script

`scripts/linux-setup.sh` is a menu that automates parts of guide 01 (UEFI only; option 1
erases a disk). It passed tests with stand-in images, but has **never been run end to end
on real hardware**.

## Earlier code

The Rust prototype that used to be here is kept in history at commit `c1b8a6f`.
