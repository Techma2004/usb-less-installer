# Dual boot: keep Windows 11, add Mint 27 (no USB, UEFI)

**Status: in progress. These steps have not been completed on a real PC yet.**

Being tried on: HP 250 G8, Celeron N4020, 8 GB RAM, 931 GB disk, Windows 11 Pro, UEFI,
Secure Boot off, BitLocker off, 100 MB EFI partition.

Do not use guides 03 or 04 here; they are for Legacy PCs. Do not change the boot mode.

## 1. Check

- `msinfo32`: BIOS Mode is **UEFI**, Secure Boot **Off**.
- Administrator Command Prompt: `manage-bde -status`. If C: is encrypted, stop until the
  owner has saved the recovery key.
- `diskmgmt.msc`: note the partitions and free space.

## 2. Prepare Windows

1. Back up important files.
2. Turn off Fast Startup (Control Panel, Power Options, Choose what the power buttons do).
3. Right-click C:, Shrink Volume. `307200` gives Linux 300 GB. Leave it unallocated.

## 3. Installer

1. Save Mint 27 Cinnamon as `C:\mint.iso` and check its checksum.
2. Install Grub2Win in EFI mode.
3. Manage Boot Menu, add entry, **Custom Code**, title `Mint Installer`:

```
set isofile=/mint.iso
search --no-floppy --set=root --file $isofile
loopback loop $isofile
linux (loop)/casper/vmlinuz boot=casper iso-scan/filename=$isofile toram ---
initrd (loop)/casper/initrd.lz
```

4. Apply, OK, restart, choose **Mint Installer**. F9 opens HP's boot menu if Grub2Win is skipped.

## 4. Install

In the live session, before opening the installer:

```bash
sudo umount -l /isodevice
```

Choose manual partitioning. **Never "Erase disk".** In the unallocated space make an ext4
partition for `/`. Use the existing 100 MB EFI partition as `/boot/efi` and **do not format it**.
Do not touch the NTFS or recovery partitions. Check the Summary before installing.

If the partition list is empty, see [guide 02, step 3](02-mint27-uefi.md).

## If something goes wrong

| Problem | Try |
|---|---|
| Grub2Win will not open | End `grub2win` in Task Manager, then Run as administrator. Reinstall if needed |
| Black screen after Mint Installer | Wait 10 minutes. Then add `nomodeset` before `---` in the `linux` line |
| Goes straight to Windows | Tap F9 and choose Grub2Win |
