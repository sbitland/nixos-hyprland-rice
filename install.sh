#!/usr/bin/env bash
#
# install.sh - install the dotfiles from this repository.
#
# By default every app folder in ./rice is symlinked into ~/.config, so a
# `git pull` immediately updates your live configuration. Use --copy if you
# would rather have independent copies.
#
# Existing files/directories are moved to ~/.config/.dotfiles-backup/<timestamp>/
# before being replaced, so nothing is lost.
#
# Usage:
#   ./install.sh                  symlink dotfiles into ~/.config (default)
#   ./install.sh --update         git pull --ff-only, then refresh installed files
#   ./install.sh --copy           copy dotfiles instead of symlinking
#   ./install.sh --dry-run        print what would be done, change nothing
#   ./install.sh --no-backup      delete existing targets instead of backing up
#   ./install.sh --sddm           also install the SDDM theme (needs root)
#   ./install.sh --ly             set up ly: print the NixOS import on NixOS,
#                                 install /etc/ly/config.ini elsewhere (needs root)
#   ./install.sh --ly-force       install /etc/ly/config.ini even on NixOS
#   ./install.sh --help           show this help
#
# On NixOS, /usr/share and /etc are managed by the Nix store, so the SDDM and
# ly files are skipped. Configure them declaratively instead (for ly, import
# rice/ly/nixos.nix), or force it with --sddm-force / --ly-force (not
# recommended).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
RICE_DIR="$SCRIPT_DIR/rice"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

# Folders inside rice/ that belong in ~/.config/<name>.
COMPONENTS=(fastfetch hypr kitty nvim quickshell rofi waybar)

MODE="symlink"
DRY_RUN=0
DO_BACKUP=1
UPDATE=0
INSTALL_SDDM=0
SDDM_FORCE=0
INSTALL_LY=0
LY_FORCE=0

usage() {
  sed -n '3,27p' "$0" | sed -e 's/^# \{0,1\}//'
}

log()  { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

# Run a command, or just print it in dry-run mode.
run() {
  if (( DRY_RUN )); then
    printf '[dry-run]'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

ORIG_ARGS=("$@")

while (( $# )); do
  case "$1" in
    -c|--copy)      MODE="copy" ;;
    -s|--symlink)   MODE="symlink" ;;
    -n|--dry-run)   DRY_RUN=1 ;;
    -u|--update)    UPDATE=1 ;;
    --no-backup)    DO_BACKUP=0 ;;
    --sddm)         INSTALL_SDDM=1 ;;
    --sddm-force)   SDDM_FORCE=1 ;;
    --ly)           INSTALL_LY=1 ;;
    --ly-force)     INSTALL_LY=1; LY_FORCE=1 ;;
    -h|--help)      usage; exit 0 ;;
    *)              die "unknown option: $1 (try --help)" ;;
  esac
  shift
done

# --update pulls the checkout first, then installs from the fresh copy. The
# DOTFILES_UPDATE_DONE guard stops the re-executed script from pulling again.
if (( UPDATE )) && [ -z "${DOTFILES_UPDATE_DONE:-}" ]; then
  command -v git >/dev/null 2>&1 || die "--update needs git in PATH"
  GIT=(git -c safe.directory="$SCRIPT_DIR" -C "$SCRIPT_DIR")
  "${GIT[@]}" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || die "--update needs this script to live in a git checkout ($SCRIPT_DIR)"

  log "Updating repository (git pull --ff-only)..."
  if (( DRY_RUN )); then
    run "${GIT[@]}" pull --ff-only
  else
    "${GIT[@]}" pull --ff-only \
      || die "git pull failed: commit, stash, resolve local changes, or fix repository permissions, then re-run --update."
    # A pull may replace this script. Re-exec the new copy so bash does not
    # keep reading a file that changed underneath it.
    export DOTFILES_UPDATE_DONE=1
    exec bash "$SCRIPT_DIR/install.sh" "${ORIG_ARGS[@]}"
  fi
fi

[ -d "$RICE_DIR" ] || die "rice/ directory not found next to this script ($RICE_DIR)"

if [ "$MODE" = "copy" ]; then
  log "Install mode: copy (use --symlink to track this repo instead)"
else
  log "Install mode: symlink (use --copy for independent copies)"
fi
log "Config directory: $CONFIG_DIR"
(( DRY_RUN )) && log "Dry run: no changes will be made"
log ""

run mkdir -p -- "$CONFIG_DIR"

BACKUP_ROOT="$CONFIG_DIR/.dotfiles-backup"
BACKUP_DIR=""

# Move an existing target out of the way before installing over it.
backup_existing() {
  local dest="$1" name="$2"

  if (( ! DO_BACKUP )); then
    log "removing existing: $dest"
    run rm -rf -- "$dest"
    return
  fi

  if [ -z "$BACKUP_DIR" ]; then
    local stamp
    stamp="$(date +%Y%m%d-%H%M%S)"
    BACKUP_DIR="$BACKUP_ROOT/$stamp"
    # Avoid colliding with a backup made in the same second.
    if [ -e "$BACKUP_DIR" ]; then
      BACKUP_DIR="$BACKUP_DIR-$$"
    fi
  fi

  log "backing up: $dest -> $BACKUP_DIR/$name"
  run mkdir -p -- "$BACKUP_DIR"
  run mv -- "$dest" "$BACKUP_DIR/$name"
}

install_component() {
  local name="$1"
  local src="$RICE_DIR/$name"
  local dest="$CONFIG_DIR/$name"

  if [ ! -d "$src" ]; then
    warn "rice/$name not found, skipping"
    return
  fi

  # Already installed as a symlink to this repo: nothing to do.
  if [ "$MODE" = "symlink" ] && [ -L "$dest" ] && [ "$(readlink -- "$dest")" = "$src" ]; then
    log "already linked: $dest"
    return
  fi

  if [ -e "$dest" ] || [ -L "$dest" ]; then
    backup_existing "$dest" "$name"
  fi

  if [ "$MODE" = "symlink" ]; then
    log "linking: $dest -> $src"
    run ln -s -- "$src" "$dest"
  else
    log "copying: $src -> $dest"
    run cp -a -- "$src" "$dest"
  fi
}

for component in "${COMPONENTS[@]}"; do
  install_component "$component"
done

# Apply the cursor theme now so it takes effect without a manual step.
if command -v hyprctl >/dev/null 2>&1; then
  if (( DRY_RUN )); then
    printf '[dry-run] %q %q %q %q\n' hyprctl setcursor Adwaita 24
  elif hyprctl setcursor Adwaita 24 >/dev/null 2>&1; then
    log "cursor set: Adwaita 24"
  else
    warn "could not set cursor now (Hyprland not running?)"
  fi
fi

# The hyprlock configs reference the wallpaper as ~/wallpaper/<file>, which
# hyprlock expands to the current user's home directory. Install the copy
# shipped in rice/wallpaper unless the user already has a file with that name.
is_vm() {
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    systemd-detect-virt --vm --quiet
    return
  fi
  # Fallback heuristics when systemd-detect-virt is unavailable.
  local product
  for product in /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor; do
    if [ -r "$product" ] && grep -Eqi 'kvm|qemu|virtualbox|vmware|hyper-v|xen|bochs|parallels' "$product"; then
      return 0
    fi
  done
  return 1
}

apply_wallpaper() {
  local wallpaper="$1"

  if ! command -v waypaper >/dev/null 2>&1; then
    warn "waypaper not found in PATH, skipping wallpaper apply"
    return
  fi

  if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -z "${DISPLAY:-}" ]; then
    log "no graphical session detected, skipping wallpaper apply"
    return
  fi

  log "applying wallpaper with waypaper: $wallpaper"
  if (( DRY_RUN )); then
    run waypaper --wallpaper "$wallpaper"
    return
  fi

  if is_vm; then
    # VM fix: hyprpaper can fail to initialize on virtualized GPUs, and
    # waypaper 2.8 uses old hyprpaper IPC incompatible with hyprpaper 0.8.x.
    # Save/apply via waypaper quietly, then apply directly via hyprpaper 0.8+ IPC.
    waypaper --wallpaper "$wallpaper" >/dev/null 2>&1 \
      || warn "waypaper failed to apply wallpaper (is the wallpaper backend running?)"

    local backend
    backend="$(awk -F' = ' '/^backend[[:space:]]*=/{gsub(/[[:space:]]/, "", $2); print $2; exit}' "${XDG_CONFIG_HOME:-$HOME/.config}/waypaper/config.ini" 2>/dev/null || true)"
    if [ "$backend" = "hyprpaper" ] && command -v hyprctl >/dev/null 2>&1; then
      if ! pgrep -x hyprpaper >/dev/null 2>&1 && command -v hyprpaper >/dev/null 2>&1; then
        hyprpaper >/dev/null 2>&1 &
        disown 2>/dev/null || true
        sleep 1
      fi
      hyprctl hyprpaper wallpaper ",$wallpaper,cover" >/dev/null 2>&1 || true
    fi
  else
    # Real hardware: apply normally via waypaper.
    waypaper --wallpaper "$wallpaper" \
      || warn "waypaper failed to apply wallpaper"
  fi
}

install_wallpaper() {
  local src="$RICE_DIR/wallpaper/wallhaven-eo2qdo.png"
  local dest="$HOME/wallpaper/wallhaven-eo2qdo.png"

  if [ ! -f "$src" ]; then
    warn "rice/wallpaper/wallhaven-eo2qdo.png not found, skipping wallpaper"
    return
  fi

  if [ -f "$dest" ]; then
    log "wallpaper already present: $dest"
  else
    log "installing wallpaper: $dest"
    run mkdir -p -- "$HOME/wallpaper"
    run cp -- "$src" "$dest"
  fi

  apply_wallpaper "$dest"
}

install_tokyo_night_icons() {
  local url="https://github.com/ljmill/tokyo-night-icons/releases/download/v0.2.0/TokyoNight-SE.tar.bz2"
  local icons_dir="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
  local dest="$icons_dir/TokyoNight-SE"
  local tmpdir archive

  if [ -d "$dest" ] && [ ! -z "$(ls -A "$dest" 2>/dev/null)" ]; then
    log "icon theme already present: $dest"
    return
  fi

  if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    warn "curl or wget not found in PATH, skipping Tokyo Night icon theme install"
    return
  fi
  if ! command -v tar >/dev/null 2>&1; then
    warn "tar not found in PATH, skipping Tokyo Night icon theme install"
    return
  fi

  log "installing Tokyo Night icon theme: $dest"
  run mkdir -p -- "$icons_dir"
  tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/tokyo-night-icons.XXXXXX")"
  archive="$tmpdir/TokyoNight-SE.tar.bz2"

  if (( DRY_RUN )); then
    run curl -fL --retry 3 -o "$archive" "$url"
    run tar -xjf "$archive" -C "$icons_dir"
    run rm -rf -- "$tmpdir"
    return
  fi

  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 -o "$archive" "$url" || {
      warn "failed to download Tokyo Night icon theme from $url"
      rm -rf -- "$tmpdir"
      return
    }
  else
    wget -O "$archive" "$url" || {
      warn "failed to download Tokyo Night icon theme from $url"
      rm -rf -- "$tmpdir"
      return
    }
  fi

  tar -xjf "$archive" -C "$icons_dir" || {
    warn "failed to extract Tokyo Night icon theme"
    rm -rf -- "$tmpdir"
    return
  }
  rm -rf -- "$tmpdir"

  # Refresh icon cache if available.
  if command -v gtk-update-icon-cache >/dev/null 2>&1 && [ -f "$dest/index.theme" ]; then
    gtk-update-icon-cache -f -t "$dest" >/dev/null 2>&1 || true
  fi

  log "Tokyo Night icon theme installed: $dest"
}

install_wallpaper
install_tokyo_night_icons

# Detect OpenRC (no systemd as PID 1 / openrc-run present) and swap power
# commands to loginctl equivalents where needed.
is_openrc() {
  if [ -f /sbin/openrc-run ] || [ -d /run/openrc ]; then
    return 0
  fi
  if command -v rc-status >/dev/null 2>&1 && [ ! -d /run/systemd/system ]; then
    return 0
  fi
  return 1
}

install_waycat_font() {
  local fonts_dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
  local dest="$fonts_dir/Waycat.ttf"
  local url="https://github.com/Atharva444/waycat/releases/latest/download/Waycat.ttf"
  local tmp

  if fc-list 2>/dev/null | grep -qi "Waycat"; then
    log "Waycat font already present"
    return
  fi
  if [ -f "$dest" ]; then
    log "Waycat font already present: $dest"
    return
  fi
  if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    warn "curl or wget not found in PATH, skipping Waycat font install"
    return
  fi

  log "installing Waycat font: $dest"
  run mkdir -p -- "$fonts_dir"
  if (( DRY_RUN )); then
    run curl -fL --retry 3 -o "$dest" "$url"
    run fc-cache -f "$fonts_dir"
    return
  fi

  tmp="$(mktemp "${TMPDIR:-/tmp}/Waycat.XXXXXX.ttf")"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 -o "$tmp" "$url" || { warn "failed to download Waycat font from $url"; rm -f -- "$tmp"; return; }
  else
    wget -O "$tmp" "$url" || { warn "failed to download Waycat font from $url"; rm -f -- "$tmp"; return; }
  fi
  mv -- "$tmp" "$dest"
  if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$fonts_dir" >/dev/null 2>&1 || true
  fi
  log "Waycat font installed: $dest"
}

apply_openrc_power_commands() {
  if ! is_openrc; then
    return
  fi

  log ""
  log "OpenRC detected: using loginctl for sleep/restart/shutdown actions"

  # In symlink mode the config dir may be a symlink into this repo. Patching in
  # place would dirty the source, so materialize the component as a real copy.
  _materialize_for_patch() {
    local component="$1" dest="$CONFIG_DIR/$component" src="$RICE_DIR/$component"
    if [ "$MODE" != "symlink" ]; then
      return 0
    fi
    if [ -L "$dest" ]; then
      local target
      target="$(readlink -- "$dest")"
      if [ "$target" = "$src" ]; then
        if (( DRY_RUN )); then
          printf '[dry-run] materialize copy for OpenRC patch: %q\n' "$dest"
          return 0
        fi
        rm -f -- "$dest"
        cp -a -- "$src" "$dest"
        log "materialized copy (OpenRC): $dest"
      fi
    fi
  }

  _patch_file() {
    local file="$1"
    shift
    if [ ! -f "$file" ]; then
      return 1
    fi
    if (( DRY_RUN )); then
      printf '[dry-run] patch openrc power commands in %q\n' "$file"
      return 0
    fi
    sed -i "$@" "$file"
  }

  _materialize_for_patch quickshell
  _materialize_for_patch hypr

  local qml="$CONFIG_DIR/quickshell/controlcenter/sections/PowerRow.qml"
  if _patch_file "$qml" \
      -e 's/\["systemctl", "suspend"\]/["loginctl", "suspend"]/g' \
      -e 's/\["systemctl", "reboot"\]/["loginctl", "reboot"]/g' \
      -e 's/\["systemctl", "poweroff"\]/["loginctl", "poweroff"]/g'; then
    log "patched: $qml"
  else
    warn "PowerRow.qml not found at $qml, skipping OpenRC power patch"
  fi

  local conf="$CONFIG_DIR/hypr/hyprlock.conf"
  if _patch_file "$conf" \
      -e 's/^    onclick = reboot now$/    onclick = loginctl reboot/' \
      -e 's/^    onclick = shutdown now$/    onclick = loginctl poweroff/' \
      -e 's/^    onclick = systemctl suspend$/    onclick = loginctl suspend/'; then
    log "patched: $conf"
  else
    warn "hyprlock.conf not found at $conf, skipping OpenRC power patch"
  fi

  # Also patch the SDDM theme hyprlock.conf if it was installed system-wide.
  local sddm_conf="/usr/share/sddm/themes/my-hyprlock/hyprlock.conf"
  if [ -f "$sddm_conf" ]; then
    if (( DRY_RUN )); then
      printf '[dry-run] patch openrc power commands in %q\n' "$sddm_conf"
    else
      if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
        sudo sed -i \
          -e 's/^    onclick = reboot now$/    onclick = loginctl reboot/' \
          -e 's/^    onclick = shutdown now$/    onclick = loginctl poweroff/' \
          -e 's/^    onclick = systemctl suspend$/    onclick = loginctl suspend/' \
          "$sddm_conf"
      else
        sed -i \
          -e 's/^    onclick = reboot now$/    onclick = loginctl reboot/' \
          -e 's/^    onclick = shutdown now$/    onclick = loginctl poweroff/' \
          -e 's/^    onclick = systemctl suspend$/    onclick = loginctl suspend/' \
          "$sddm_conf"
      fi
      log "patched: $sddm_conf"
    fi
  fi
}

install_waycat_font
apply_openrc_power_commands

install_sddm_theme() {
  local theme_src="$RICE_DIR/sddm/my-hyprlock"
  local theme_dest="/usr/share/sddm/themes/my-hyprlock"
  local conf_src="$RICE_DIR/sddm/theme.conf"
  local conf_dest="/etc/sddm.conf.d/theme.conf"
  local -a SUDO=()

  [ -d "$theme_src" ] || { warn "rice/sddm/my-hyprlock not found, skipping SDDM"; return; }

  if [ -e /etc/NIXOS ] && (( ! SDDM_FORCE )); then
    warn "NixOS detected: /usr/share and /etc are managed by the Nix store."
    warn "Configure SDDM declaratively (services.displayManager.sddm.theme),"
    warn "or re-run with --sddm --sddm-force to attempt a manual install."
    return
  fi

  if [ "$(id -u)" -ne 0 ]; then
    command -v sudo >/dev/null 2>&1 || die "root or sudo is required for --sddm"
    SUDO=(sudo)
  fi

  log ""
  log "Installing SDDM theme (requires root)..."
  run "${SUDO[@]}" mkdir -p -- /usr/share/sddm/themes /etc/sddm.conf.d
  run "${SUDO[@]}" rm -rf -- "$theme_dest"
  run "${SUDO[@]}" cp -a -- "$theme_src" "$theme_dest"
  run "${SUDO[@]}" cp -- "$conf_src" "$conf_dest"
  log "SDDM theme installed. Test with:"
  log "  sddm-greeter-qt6 --test-mode --theme $theme_dest"
}

if (( INSTALL_SDDM )); then
  install_sddm_theme
  # If OpenRC was detected earlier, also patch the installed SDDM theme copy.
  if is_openrc; then
    sddm_conf="/usr/share/sddm/themes/my-hyprlock/hyprlock.conf"
    if [ -f "$sddm_conf" ]; then
      if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
        sudo sed -i \
          -e 's/^    onclick = reboot now$/    onclick = loginctl reboot/' \
          -e 's/^    onclick = shutdown now$/    onclick = loginctl poweroff/' \
          -e 's/^    onclick = systemctl suspend$/    onclick = loginctl suspend/' \
          "$sddm_conf"
      else
        sed -i \
          -e 's/^    onclick = reboot now$/    onclick = loginctl reboot/' \
          -e 's/^    onclick = shutdown now$/    onclick = loginctl poweroff/' \
          -e 's/^    onclick = systemctl suspend$/    onclick = loginctl suspend/' \
          "$sddm_conf"
      fi
      log "patched (OpenRC): $sddm_conf"
    fi
  fi
fi

install_ly_config() {
  local src="$RICE_DIR/ly/config.ini"
  local module="$RICE_DIR/ly/nixos.nix"
  local dest="/etc/ly/config.ini"
  local -a SUDO=()

  if [ -e /etc/NIXOS ] && (( ! LY_FORCE )); then
    log ""
    log "NixOS detected: not writing $dest (managed by the Nix store)."
    log "Import the ly module instead, for example:"
    log ""
    log "  # configuration.nix"
    log "  imports = [ $module ];"
    log ""
    log "Copy it somewhere permanent first if this checkout will move. Any"
    log "services.displayManager.ly settings you already have take precedence."
    log "Or re-run with --ly --ly-force to attempt a manual install."
    return
  fi

  [ -f "$src" ] || { warn "rice/ly/config.ini not found, skipping ly"; return; }

  if [ "$(id -u)" -ne 0 ]; then
    command -v sudo >/dev/null 2>&1 || die "root or sudo is required for --ly"
    SUDO=(sudo)
  fi

  log ""
  log "Installing ly config (requires root)..."
  run "${SUDO[@]}" mkdir -p -- /etc/ly

  if [ -e "$dest" ] || [ -L "$dest" ]; then
    if (( DO_BACKUP )); then
      local stamp
      stamp="$(date +%Y%m%d-%H%M%S)"
      log "backing up: $dest -> $dest.bak.$stamp"
      run "${SUDO[@]}" cp -a -- "$dest" "$dest.bak.$stamp"
    else
      log "overwriting existing: $dest"
    fi
    # On NixOS the file is usually a symlink into the read-only Nix store.
    if [ -L "$dest" ]; then
      run "${SUDO[@]}" rm -f -- "$dest"
    fi
  fi

  run "${SUDO[@]}" cp -- "$src" "$dest"
  log "ly config installed: $dest"
  log "Restart ly (or reboot) to apply it."
}

if (( INSTALL_LY )); then
  install_ly_config
fi

# --- sanity checks ---------------------------------------------------------

check_binary() {
  local bin="$1" hint="$2"
  command -v "$bin" >/dev/null 2>&1 || warn "'$bin' not found in PATH ($hint)"
}

log ""
log "Checking dependencies..."
check_binary Hyprland  "install the Hyprland compositor"
check_binary hyprctl   "part of Hyprland"
check_binary waybar    "install waybar"
check_binary rofi      "install rofi"
check_binary nvim      "install neovim"
check_binary fastfetch "install fastfetch"
check_binary quickshell    "install quickshell (control center and OpenCode chat)"
check_binary opencode      "install opencode (chat panel backend)"
check_binary brightnessctl "install brightnessctl (brightness slider)"

# hyprland.lua sets XCURSOR_THEME=Adwaita. Without that theme Hyprland falls
# back to its built-in logo cursor.
cursor_theme_found=0
for dir in \
  "$HOME/.local/share/icons/Adwaita" \
  "$HOME/.icons/Adwaita" \
  "$HOME/.nix-profile/share/icons/Adwaita" \
  "/run/current-system/sw/share/icons/Adwaita" \
  "/usr/share/icons/Adwaita"; do
  if [ -d "$dir" ]; then
    cursor_theme_found=1
    break
  fi
done
if (( ! cursor_theme_found )); then
  warn "cursor theme 'Adwaita' not found (XCURSOR_THEME in hyprland.lua)."
  warn "Hyprland will fall back to its logo cursor until it is installed:"
  warn "  NixOS:         add adwaita-icon-theme to environment.systemPackages"
  warn "                 or: nix-env -iA nixos.adwaita-icon-theme"
  warn "  Arch:          sudo pacman -S adwaita-icon-theme"
  warn "  Debian/Ubuntu: sudo apt install adwaita-icon-theme"
fi

log ""
log "Done."
if [ -n "$BACKUP_DIR" ]; then
  log "Backups of replaced files: $BACKUP_DIR"
fi
