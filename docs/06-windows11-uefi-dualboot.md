# Dual boot: keep Windows 11, add Mint 27 (no USB, UEFI)

**Status: worked.** Done on 30 December 2026 on an HP laptop: 8 GB RAM, 1 TB hard disk,
Windows 11 Pro, UEFI, Secure Boot off, BitLocker off. Both systems were kept.
The boot menu theme and boot order (step 6) were still pending.

Do not use guides 03 or 04 here; they are for Legacy PCs. Do not change the boot mode.

## 1. Check

- `msinfo32`: BIOS Mode is **UEFI**, Secure Boot **Off**.
- Administrator Command Prompt: `manage-bde -status`. If C: is encrypted, stop until the
  owner has saved the recovery key.
- `diskmgmt.msc`: note the partitions and free space.

## 2. Prepare Windows

1. Back up important files.
2. Turn off Fast Startup (Control Panel, Power Options, Choose what the power buttons do).
3. Right-click C:, Shrink Volume. `307200` gives Linux 300 GiB, which the Mint installer
   shows as about **322 GB**. Same space; do not shrink again. Leave it unallocated.

## 3. Add the installer to the boot menu

1. Save Mint 27 Cinnamon as `C:\mint.iso` and check its checksum.
2. Open (mount) the ISO, confirm `casper\vmlinuz` and `casper\initrd.lz` exist, then eject it.
3. Install Grub2Win in EFI mode.
4. Add this entry:

```
menuentry "Mint Installer" {
    set isofile=/mint.iso
    search --no-floppy --set=root --file $isofile
    loopback loop $isofile
    linux (loop)/casper/vmlinuz boot=casper iso-scan/filename=$isofile toram ---
    initrd (loop)/casper/initrd.lz
}
```

### If the Grub2Win window will not open

The boot menu can still work. Edit its config by hand:

1. Copy `C:\grub2\grub.cfg` to `grub.cfg.bak`.
2. Open **Notepad as administrator**, open `C:\grub2\grub.cfg`.
3. Paste the entry at the **end** of the file, outside any other `{ }` block, and save.

Clicking Apply in Grub2Win later rewrites this file and removes the entry.
The cause was not confirmed. Security software blocking the program is possible;
an empty Windows Security protection history does not rule that out.

## 4. Boot the installer

Restart and choose **Mint Installer**. The screen can stay black for several minutes
(about 3 GB is being copied into memory). Wait 10 minutes before trying anything else.
If it is still stuck, add `nomodeset` before `---`.

If there is no installer icon on the desktop, open the menu and search for **Install**.
First run (a "no mount point" message is fine):

```bash
sudo umount -l /isodevice
```

## 5. Install

Choose manual partitioning. **Never "Erase disk"**: it can wipe Windows.

In GParted, create one ext4 partition in the free space. Then:

| Partition (on this PC) | Use | Format |
|---|---|---|
| sda1, 100 MB FAT32 (EFI) | `/boot/efi` | **No** |
| sda2, 16 MB | leave | No |
| sda3, NTFS (Windows C:) | leave | No |
| sda4, NTFS (recovery) | leave | No |
| sda5, new ext4 | `/` | Yes |

- Boot loader: on, install on `/dev/sda`.
- Swapfile: 8.3 GB was used.
- Summary: only the new partition may be formatted.

The partition list appeared normally. If it is empty, see [guide 02, step 3](02-mint27-uefi.md).

## 6. After installing (not yet done on this PC)

**Theme.** Follow the boot menu section of [guide 05](05-after-install.md). No USB is needed.
Then make sure Windows is listed:

```bash
echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub.d/99_menu.cfg
```
```bash
sudo update-grub
```

Look for **Windows Boot Manager**. Restart and test both systems.

**Retire Grub2Win**, only after Mint's own menu boots (F9, then the `ubuntu` entry):

1. In Windows, uninstall Grub2Win. You can also delete `C:\mint.iso`.
2. In Mint (F9 if needed), list the boot entries:

```bash
sudo efibootmgr
```

3. Put `ubuntu` first and Windows second, using **your** numbers:

```bash
sudo efibootmgr -o XXXX,YYYY
```

Restart twice to confirm. Some HP firmware ignores the order; F9 still works.
