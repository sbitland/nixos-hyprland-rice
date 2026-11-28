# SDDM & Hyprlock Unified Theme

This package contains the files to replicate your `hyprlock.conf` appearance inside SDDM.

## Contents
- `my-hyprlock/`: The SDDM theme directory containing:
  - `Main.qml`: Greeter layout matching `hyprlock.conf` (Qt6 compatible).
  - `metadata.desktop`: SDDM theme metadata descriptor.
  - `background.jpg`: Blurred wallpaper.
- `hyprlock.conf`: Your current Hyprland lockscreen configuration.
- `theme.conf`: The SDDM configuration snippet specifying `ThemeDir` and `Current`.

## Installation (NixOS or Linux)

1. Copy the theme folder to `/usr/share/sddm/themes/`:
   ```bash
   sudo cp -r my-hyprlock /usr/share/sddm/themes/
   ```

2. Copy `theme.conf` to `/etc/sddm.conf.d/`:
   ```bash
   sudo cp theme.conf /etc/sddm.conf.d/theme.conf
   ```

3. Test without rebooting:
   ```bash
   sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/my-hyprlock
   ```
