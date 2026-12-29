# Dual boot: keep Windows 10, add Linux Mint (no USB, Legacy BIOS)

Used on: HP EliteBook 2170p, i7, 8 GB RAM, 298 GB disk, Windows 10 Pro, BIOS mode **Legacy**.

## 1. Check the PC (in Windows)

- `Win + R` → `msinfo32`: note **BIOS Mode** and Secure Boot.
- `Win + R` → `diskmgmt.msc`: note the partitions and free space.

This guide is for **Legacy**. Do not change the boot mode.

![Disk Management before shrinking C:](img/windows-disks.jpg)
*Disk Management before shrinking C:*

## 2. Prepare

1. Back up the owner's files.
2. In Disk Management, shrink `C:` and leave about 100 GB **unallocated**.
3. Download Mint Cinnamon and save it as `C:\mint.iso`. (The version installed here was 22.3.)
4. Install **Grub2Win** (3.0.5.6 was used).

## 3. Add the installer to the boot menu

Grub2Win → Manage Boot Menu → add an entry, type **Custom Code**, title `Mint Installer`.
The code below was rebuilt after the fact; the original was not saved.

```
set isofile=/mint.iso
search --no-floppy --set=root --file $isofile
loopback loop $isofile
linux (loop)/casper/vmlinuz boot=casper iso-scan/filename=$isofile toram ---
initrd (loop)/casper/initrd.lz
```

Restart and choose **Mint Installer**.

![Choosing Custom Code for a new entry](img/grub2win-custom-code.jpg)
*Choosing Custom Code for a new entry*

![Mint Installer listed in the Grub2Win menu](img/grub2win-menu.jpg)
*Mint Installer listed in the Grub2Win menu*

## 4. Install

`toram` loads Mint into memory, so nothing needs unmounting first
(`umount /isodevice` answering "no mount point specified" is fine).

- Choose **Something else** (manual). Never "Erase disk".
- In the unallocated space create an ext4 partition mounted at `/`.
- Do not format or resize any NTFS partition.
- Boot loader: the whole disk (`/dev/sdX`), not a partition.
- On a Legacy PC, do not add an EFI partition. (This install ended up with one, which is the
  likely reason for the loop in guide 04.)

If it reboot-loops afterwards, **do not reinstall**: go to [guide 04](04-fix-reset-system-loop.md).

## 5. Remove Grub2Win

Once Mint's own menu starts both systems, in Windows: Settings → Apps → **Grub2Win** → Uninstall.
If it still appears at startup: `msconfig` → Boot → delete the Grub2Win entry only.
