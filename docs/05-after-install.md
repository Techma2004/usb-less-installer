# After installing

## Compressed RAM (zram), for low-memory PCs

Used on the 3 GB Kubuntu laptop.

```bash
sudo apt install systemd-zram-generator
```
```bash
printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\nswap-priority = 100\n' | sudo tee /etc/systemd/zram-generator.conf
```
```bash
sudo systemctl daemon-reload && sudo systemctl restart systemd-zram-setup@zram0.service && swapon --show
```

## Mac-like look (KDE or GNOME)

`bash scripts/linux-setup.sh`, option 3. It installs the WhiteSur themes and prints the steps
to finish by hand.

## Wrong symbols on the keyboard

Look above the **2** key: `"` means **English (UK)**, `@` means **English (US)**.

Desktop: Keyboard settings → Layouts → add the right one, remove the other.

Login screen too:

```bash
sudo dpkg-reconfigure keyboard-configuration
```

Choose Generic 105-key PC, then your layout, AltGr default, no compose key. Restart.

On a UK keyboard: `#` is left of Enter, `@` is Shift + `'`, `"` is Shift + 2, `£` is Shift + 3.

![A UK keyboard: " above the 2](img/uk-keyboard.jpg)
*A UK keyboard: " above the 2*

![Pick Generic 105-key PC here, further up the list](img/keyboard-model.jpg)
*Pick Generic 105-key PC here, further up the list*

## A nicer boot menu (Mint)

![Boot menu preview, from a virtual machine](boot-menu.png)

Run these in Mint, pasting each block whole. Nothing needs downloading.

**1. Create the font**

```bash
sudo mkdir -p /boot/grub/themes/clean && sudo grub-mkfont -s 24 -o /boot/grub/themes/clean/f24.pf2 /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf
```

**2. Create the theme**

```bash
sudo tee /boot/grub/themes/clean/theme.txt > /dev/null <<'EOT'
title-text: ""
desktop-color: "#1e1f26"
+ label {
  left = 0
  top = 18%
  width = 100%
  align = "center"
  color = "#ffffff"
  font = "DejaVu Sans Regular 24"
  text = "Choose your system"
}
+ boot_menu {
  left = 35%
  top = 30%
  width = 45%
  height = 45%
  item_font = "DejaVu Sans Regular 24"
  item_color = "#8a8d99"
  selected_item_color = "#87cf3e"
  item_height = 40
  item_spacing = 10
}
+ label {
  id = "__timeout__"
  left = 0
  top = 82%
  width = 100%
  align = "center"
  color = "#8a8d99"
  font = "DejaVu Sans Regular 24"
  text = "Starting in %d seconds"
}
EOT
```

**3. Turn it on**

```bash
printf 'GRUB_TIMEOUT_STYLE=menu\nGRUB_TIMEOUT=15\nGRUB_GFXMODE=auto\nGRUB_THEME=/boot/grub/themes/clean/theme.txt\n' | sudo tee /etc/default/grub.d/99_menu.cfg
```
```bash
sudo update-grub
```

To undo:

```bash
sudo sed -i '/GRUB_THEME/d' /etc/default/grub.d/99_menu.cfg && sudo update-grub
```

## Clean up the helper Debian drive

Only if you added the "Mint 27 installer" entry from guide 02:

```bash
sudo sed -i '/^menuentry "Mint 27 installer"/,/^}/d' /etc/grub.d/40_custom
```
```bash
sudo rm /mint.iso && sudo update-grub
```
