# nixos-hyprland-rice

My personal [Hyprland](https://hypr.land/) desktop configuration on NixOS, with a
Tokyo Night inspired theme. The configs should work on other distributions too.

## What's included

| Component | Description |
| --- | --- |
| `hypr` | Hyprland (`hyprland.lua`), Hyprlock and Hyprpaper configs |
| `waybar` | Waybar status bar, Tokyo Night styling, custom power menu |
| `rofi` | Rofi launcher with a Tokyo Night theme |
| `nvim` | Neovim configuration based on [LazyVim](https://www.lazyvim.org/) |
| `fastfetch` | Fastfetch system info config |
| `sddm` | Optional SDDM login theme (`my-hyprlock`) |

## Installation

```bash
git clone https://github.com/sbitland/nixos-hyprland-rice.git
cd nixos-hyprland-rice
./install.sh
```

By default, `install.sh` symlinks each app folder in `rice/` into
`~/.config/<app>`. This means a `git pull` immediately updates your live
configuration. Any existing files are moved to
`~/.config/.dotfiles-backup/<timestamp>/` first, so nothing is lost.

To copy the files instead of symlinking them:

```bash
./install.sh --copy
```

### Options

```text
./install.sh                  symlink dotfiles into ~/.config (default)
./install.sh --copy           copy dotfiles instead of symlinking
./install.sh --dry-run        print what would be done, change nothing
./install.sh --no-backup      delete existing targets instead of backing up
./install.sh --sddm           also install the SDDM theme (needs root)
./install.sh --help           show this help
```

After installing, log out and back in (or restart Hyprland), then run:

```bash
hyprctl setcursor Adwaita 24
```

## Dependencies

The script checks for these binaries and warns if they are missing:

- `Hyprland` / `hyprctl` — the compositor
- `waybar`
- `rofi`
- `neovim`
- `fastfetch`

The Hyprland config also references:

- `kitty` (terminal)
- `thunar` (file manager)
- `JetBrainsMono Nerd Font` (Waybar font)
- `adwaita-icon-theme` (cursor theme set in `hyprland.lua`)

On NixOS, adding these to `environment.systemPackages` is usually the simplest
way to install them. Without `adwaita-icon-theme`, Hyprland falls back to its
built-in logo cursor.

## SDDM theme

`--sddm` installs `rice/sddm/my-hyprlock` to
`/usr/share/sddm/themes/my-hyprlock` and copies `theme.conf` to
`/etc/sddm.conf.d/`.

On NixOS, `/usr/share` and `/etc` are managed by the Nix store, so the theme is
skipped by default. Configure it declaratively instead, for example via
`services.displayManager.sddm.theme`, or force a manual install with
`./install.sh --sddm --sddm-force` (not recommended).

## Repository layout

```text
.
├── install.sh
├── LICENSE
└── rice/
    ├── fastfetch/
    ├── hypr/
    ├── nvim/
    ├── rofi/
    ├── sddm/
    └── waybar/
```
