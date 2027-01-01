# nixos-hyprland-rice

My personal [Hyprland](https://hypr.land/) desktop configuration on NixOS, with a
Tokyo Night inspired theme. The configs should work on other distributions too.

## Screenshot

![Desktop screenshot](screenshots/screenshot-20261220-213454.png)

## What's included

| Component | Description |
| --- | --- |
| `hypr` | Hyprland (`hyprland.lua`), Hyprlock and Hyprpaper configs |
| `kitty` | Kitty terminal config and current theme |
| `waybar` | Waybar status bar and Tokyo Night styling |
| `quickshell` | Quickshell control center (Wi-Fi, Bluetooth, sound, brightness, notifications) and OpenCode chat panel |
| `rofi` | Rofi launcher with a Tokyo Night theme |
| `nvim` | Neovim configuration based on [LazyVim](https://www.lazyvim.org/) |
| `fastfetch` | Fastfetch system info config |
| `wallpaper` | Hyprlock wallpaper, installed to `~/wallpaper` |
| `sddm` | Optional SDDM login theme (`my-hyprlock`) |
| `ly` | Optional ly display manager config and NixOS module |

## Installation

### Method 1: install script (any distro)

```bash
git clone https://github.com/sbitland/nixos-hyprland-rice.git
cd nixos-hyprland-rice
./install.sh
```

By default, `install.sh` symlinks each app folder in `rice/` into
`~/.config/<app>`. This means a `git pull` immediately updates your live
configuration. Any existing files are moved to
`~/.config/.dotfiles-backup/<timestamp>/` first, so nothing is lost.

The lock-screen wallpaper is copied to `~/wallpaper/wallhaven-eo2qdo.png` if
that file does not already exist. The Hyprlock configs reference it as
`~/wallpaper/wallhaven-eo2qdo.png`, which resolves to the current user's home
directory.

To copy the files instead of symlinking them:

```bash
./install.sh --copy
```

#### Options

```text
./install.sh                  symlink dotfiles into ~/.config (default)
./install.sh --update         git pull --ff-only, then refresh installed files
./install.sh --copy           copy dotfiles instead of symlinking
./install.sh --dry-run        print what would be done, change nothing
./install.sh --no-backup      delete existing targets instead of backing up
./install.sh --sddm           also install the SDDM theme (needs root)
./install.sh --ly             set up ly (NixOS hint or install config)
./install.sh --ly-force       install ly config even on NixOS
./install.sh --help           show this help
```

#### Updating

```bash
./install.sh --update
```

This fast-forwards the checkout with `git pull --ff-only` and re-applies the
installation. It is mainly useful for `--copy` installs and for picking up
newly added components; with the default symlink install, a plain `git pull`
already updates the live configuration.

After installing, log out and back in (or restart Hyprland).

### Method 2: Home Manager (NixOS flakes)

If you manage your system with a Nix flake, you can let
[Home Manager](https://github.com/nix-community/home-manager) own the dotfile
symlinks instead of using `install.sh`. This uses
`mkOutOfStoreSymlink`, so the links point at your git checkout (mutable) — a
`git pull` still updates the live config, just like the default `install.sh`
mode.

1. Clone the repo (if you haven't already):

   ```bash
   git clone https://github.com/sbitland/nixos-hyprland-rice.git ~/nixos-hyprland-rice
   ```

2. Add a Home Manager module (e.g. `home.nix`):

   ```nix
   { config, pkgs, ... }:
   let
     dotfiles = "${config.home.homeDirectory}/nixos-hyprland-rice/rice";
     link = config.lib.file.mkOutOfStoreSymlink;
   in
   {
     home.username = "your-user";
     home.homeDirectory = "/home/your-user";
     home.stateVersion = "24.11"; # set once; don't change later

     programs.home-manager.enable = true;

     xdg.configFile = {
       "hypr".source       = link "${dotfiles}/hypr";
       "kitty".source      = link "${dotfiles}/kitty";
       "waybar".source     = link "${dotfiles}/waybar";
       "quickshell".source = link "${dotfiles}/quickshell";
       "rofi".source       = link "${dotfiles}/rofi";
       "nvim".source       = link "${dotfiles}/nvim";
       "fastfetch".source  = link "${dotfiles}/fastfetch";
     };

     # Match GTK apps (Thunar, etc.) to the Tokyo Night Hyprland theme.
     gtk = {
       enable = true;
       theme = {
         name = "Tokyonight-Dark";
         package = pkgs.tokyonight-gtk-theme;
       };
       iconTheme = {
        name = "TokyoNight-SE";
        # TokyoNight-SE icons come from https://github.com/ljmill/tokyo-night-icons
        # Method 1 (install.sh) installs them to ~/.local/share/icons/TokyoNight-SE.
        # The package below provides Tokyonight-Dark icons as a Nix-managed fallback.
        package = pkgs.tokyonight-gtk-theme.override { iconVariants = [ "Dark" ]; };
      };
       gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
       gtk4.extraConfig.gtk-application-prefer-dark-theme = 1;
     };

     dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";

     # Hyprlock expects ~/wallpaper/wallhaven-eo2qdo.png
     home.file."wallpaper/wallhaven-eo2qdo.png".source =
       link "${dotfiles}/wallpaper/wallhaven-eo2qdo.png";
   }
   ```

3. Wire it into your flake:

   ```nix
   {
     inputs = {
       nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
       home-manager = {
         url = "github:nix-community/home-manager";
         inputs.nixpkgs.follows = "nixpkgs";
       };
     };

     outputs = { nixpkgs, home-manager, ... }: {
       nixosConfigurations.your-host = nixpkgs.lib.nixosSystem {
         system = "x86_64-linux";
         modules = [
           ./configuration.nix
           home-manager.nixosModules.home-manager
           {
             home-manager.useGlobalPkgs = true;
             home-manager.useUserPackages = true;
             home-manager.backupFileExtension = "backup";
             home-manager.users.your-user = import ./home.nix;
           }
         ];
       };
     };
   }
   ```

4. Apply and relog:

   ```bash
   sudo nixos-rebuild switch --flake /etc/nixos#your-host
   ```

Notes:
- Don't run `install.sh --copy` alongside this; `mkOutOfStoreSymlink` is the HM equivalent of the default symlink mode.
- If `~/.config/<name>` already exists, Home Manager will back it up (with `backupFileExtension`) before linking.
- `rice/ly/nixos.nix` and `rice/sddm` are system-level components, not Home Manager modules. For ly on NixOS, import `rice/ly/nixos.nix` from your `configuration.nix`.
- After switching, log out/in or restart Hyprland. If the cursor wasn't applied: `hyprctl setcursor Adwaita 24`.

## Control center

`rice/quickshell/controlcenter` is a [Quickshell](https://quickshell.org/)
control center that replaces the need for separate tray applets. It provides:

- Wi-Fi on/off, scanning, and connecting (with an inline password prompt)
- Bluetooth on/off, scanning, and connect/disconnect for paired devices
- PipeWire output volume and mute
- Screen brightness via `brightnessctl`
- A notification daemon with history, per-notification dismiss, clear-all, and a
  do-not-disturb toggle. New notifications also appear as toasts below Waybar.
- Session actions in a fixed footer: lock, sleep, log out, restart, and shut down.

The Waybar gear (`custom/controlcenter`) toggles it. Quickshell is started with
Hyprland; the module also starts it on demand if it is not running. The panel
also closes with `Esc` or by clicking outside the card.

Waybar also shows the current brightness next to the volume module. It reads
the same backlight device as this panel, and scrolling it adjusts the level
through `brightnessctl`, so the two always show the same number.

The card is translucent and blurred by the layer rules in `hyprland.lua`
(`quickshell:controlcenter` and `quickshell:notifications`). The blur uses
`ignore_alpha`, so only the card is blurred rather than the whole screen.

You can control it without Waybar:

```bash
qs -c controlcenter ipc call controlCenter toggle   # or open / close
```

## OpenCode chat

The NixOS glyph on the left of Waybar (`custom/opencode`) toggles a Quickshell
chat panel backed by [OpenCode](https://opencode.ai/). It talks to the local
OpenCode service through its HTTP API, so sessions, models, agents, tool calls,
permission prompts and history are the same as in the TUI — just in a GUI.

The panel shows a session list, streams assistant replies and reasoning, renders
markdown, and lets you switch model/agent, run slash commands, interrupt a
response, compact context and answer permission requests. Enter sends,
Shift+Enter inserts a newline, and `Esc` closes the panel.

The service address and password are read at runtime from
`~/.local/state/opencode/service.json` (or `OPENCODE_URL` and
`OPENCODE_PASSWORD`), so nothing secret is stored in the dotfiles. Start
`opencode` at least once to create that file. Quickshell is started with
Hyprland, and the Waybar module also starts it on demand.

The card uses layer namespace `quickshell:opencode`, with a matching blur rule
in `hyprland.lua`.

You can also control it directly:

```bash
qs -c opencode ipc call opencodeChat toggle   # or open / close
```

A Hyprland global shortcut named `opencodeChatToggle` is registered by
Quickshell and can be bound in `hyprland.lua`.

## Keybindings

Main modifier: `SUPER` (Windows key). These are defined in `rice/hypr/hyprland.lua`.

| Keybind | Action |
| --- | --- |
| `SUPER + Q` | Close focused window |
| `SUPER + M` | Exit/shutdown session (`hyprshutdown` if available, else Hyprland exit) |
| `SUPER + E` | Open file manager (`thunar`) |
| `SUPER + V` | Toggle floating for focused window |
| `SUPER + D` | Open app launcher (`rofi -show drun`) |
| `SUPER + P` | Toggle pseudo tiling (dwindle) |
| `SUPER + J` | Toggle split (dwindle) |
| `SUPER + Arrow Keys` | Move focus (left/right/up/down) |
| `SUPER + N` | Screenshot region: save to `~/screenshots/` and copy to clipboard (`grim` + `slurp` + `wl-copy`) |
| `SUPER + [1-9,0]` | Switch to workspace 1-10 |
| `SUPER + SHIFT + [1-9,0]` | Move focused window to workspace 1-10 |
| `SUPER + S` | Toggle special workspace `magic` (scratchpad) |
| `SUPER + SHIFT + S` | Move focused window to special workspace `magic` |
| `SUPER + Mouse Wheel` | Switch to previous/next existing workspace |
| `SUPER + LMB drag` | Move window |
| `SUPER + RMB drag` | Resize window |
| `XF86AudioRaiseVolume` | Raise volume (PipeWire/WirePlumber via `wpctl`) |
| `XF86AudioLowerVolume` | Lower volume (PipeWire/WirePlumber via `wpctl`) |
| `XF86AudioMute` | Toggle output mute |
| `XF86AudioMicMute` | Toggle microphone mute |
| `XF86MonBrightnessUp` | Increase brightness (`brightnessctl`) |
| `XF86MonBrightnessDown` | Decrease brightness (`brightnessctl`) |
| `XF86AudioNext` | Next track (`playerctl`) |
| `XF86AudioPause` / `XF86AudioPlay` | Play/pause (`playerctl`) |
| `XF86AudioPrev` | Previous track (`playerctl`) |

Notes:
- The screenshot keybind saves the selected region to `~/screenshots/screenshot-YYYYMMDD-HHMMSS.png` and also copies it to the clipboard. If you want annotation/editing, you can optionally adapt it to use `satty` (for example, pipe the capture into `satty`).
- Media keys use `playerctl` (install it if you want media key support).

## Dependencies

The script checks for these binaries and warns if they are missing:

- `Hyprland` / `hyprctl` — the compositor
- `waybar`
- `quickshell` — the control center and OpenCode chat panel (`rice/quickshell`)
- `opencode` — the local AI service used by the chat panel
- `brightnessctl` — the brightness slider
- `rofi`
- `neovim`
- `fastfetch`

The control center uses the running desktop services rather than shelling out
for most features, so NetworkManager, BlueZ (the Bluetooth daemon), and
PipeWire/WirePlumber need to be enabled.

The Hyprland config also references:

- `kitty` (terminal)
- `thunar` (file manager)
- `JetBrainsMono Nerd Font` (Waybar and Rofi font)
- `adwaita-icon-theme` (cursor theme set in `hyprland.lua`)

Screenshot tooling:

- `grim` — captures screenshots on Wayland (required for the screenshot keybind)
- `slurp` — selects a screen region (required for the screenshot keybind)
- `wl-clipboard` — copies the screenshot to the clipboard (`wl-copy`, required for the screenshot keybind)
- `satty` — screenshot annotation/editor (optional; adapt the screenshot keybind if you want to use it)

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

## ly display manager

`rice/ly` contains two options depending on your distribution:

- `rice/ly/nixos.nix` — a NixOS module that enables ly with these settings
  (matrix animation, big clock, etc.)
- `rice/ly/config.ini` — the same settings as a plain ly config for other
  distributions

On NixOS, `/etc` is managed by the Nix store, so `./install.sh --ly` does not
write the config. It prints the import path instead. Copy the module somewhere
permanent and add it to your `configuration.nix`:

```nix
imports = [ ./ly.nix ];
```

If you already configure `services.displayManager.ly.settings`, you can still
import the module: its values use `mkDefault`, so your own settings win.

On other distributions, `./install.sh --ly` copies `rice/ly/config.ini` to
`/etc/ly/config.ini`, backing up an existing file to
`/etc/ly/config.ini.bak.<timestamp>`. Restart ly or reboot to apply it. Use
`--ly-force` to write the config even on NixOS (not recommended).

## Repository layout

```text
.
├── install.sh
├── LICENSE
└── rice/
    ├── fastfetch/
    ├── hypr/
    ├── kitty/
    ├── ly/
    ├── nvim/
    ├── quickshell/
    ├── rofi/
    ├── sddm/
    ├── wallpaper/
    └── waybar/
```

## Contributors

See [CONTRIBUTORS.md](CONTRIBUTORS.md).
