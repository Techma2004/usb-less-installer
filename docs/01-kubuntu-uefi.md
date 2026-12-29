# Kubuntu 26.04 from a partition on the same disk

Used on: HP laptop, 500 GB disk, 3 GB RAM, UEFI. Run from Debian on an external drive.
**Everything on the internal disk is erased.**

## 1. Partition the internal disk (GParted)

Device → Create Partition Table → **gpt**, then create:

| # | Size | File system | Label | Flags |
|---|---|---|---|---|
| 1 | 1024 MiB | fat32 | EFI | boot, esp |
| 2 | 8 GiB | linux-swap | SWAP | |
| 3 | the rest | ext4 | KUBUNTU | |
| 4 | 10 GiB, at the **end** | ext4 | KUBUSETUP | |

Partition 4 must be ext4: the Kubuntu system image is over 4 GB and does not fit on FAT32.

![Creating partition 1 (EFI)](img/kubuntu-new-partition.jpg)
*Creating partition 1 (EFI)*

![An early layout. The installer partition was later moved to the end and reformatted as ext4, as in the table](img/kubuntu-partitions.jpg)
*An early layout. The installer partition was later moved to the end and reformatted as ext4, as in the table*

## 2. Check the ISO

```bash
sha256sum ~/Downloads/kubuntu-26.04*.iso
```

Compare with the checksum on the download page.

## 3. Copy the installer

```bash
sudo mkdir -p /mnt/iso /mnt/efi /mnt/setup
```
```bash
sudo mount -o loop,ro ~/Downloads/kubuntu-26.04*.iso /mnt/iso
```
```bash
sudo mount /dev/sdX4 /mnt/setup
```
```bash
sudo mount /dev/sdX1 /mnt/efi
```
```bash
sudo cp -a /mnt/iso/. /mnt/setup/
```
```bash
sudo cp -r /mnt/iso/EFI /mnt/efi/
```
```bash
sync && sudo umount /mnt/iso /mnt/setup /mnt/efi
```

## 4. Boot it

Shut down, unplug the external drive, turn Secure Boot off, start the PC.
You should see **Try or Install Kubuntu**. If you get a `grub>` prompt:

```
search --set=root --label KUBUSETUP
configfile /boot/grub/grub.cfg
```

![The installer booting from the internal disk](img/kubuntu-boot-menu.jpg)
*The installer booting from the internal disk*

## 5. Install (choose Manual partitioning)

| Partition | Content | Mount point |
|---|---|---|
| sdX1 | Format fat32, flag boot | `/boot/efi` |
| sdX2 | Keep | swap |
| sdX3 | Format ext4 | `/` |
| sdX4 | **Do not touch** | |

Never choose "Erase disk" or "New Partition Table". The Summary should format only sdX1 and sdX3.

![Summary screen before installing](img/kubuntu-summary.jpg)
*Summary screen before installing*

## 6. Turn on the swap partition

The installer did not use it:

```bash
sudo swapon -L SWAP
```
```bash
echo 'LABEL=SWAP none swap sw 0 0' | sudo tee -a /etc/fstab
```

## 7. Get the 10 GiB back

From the external Debian drive, open GParted: delete KUBUSETUP, then resize
partition 3 to fill the space.
