#!/usr/bin/env bash
set -euo pipefail

wallpaper="$HOME/wallpaper/wallhaven-eo2qdo.png"
config="${XDG_CONFIG_HOME:-$HOME/.config}/waypaper/config.ini"

is_vm() {
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    systemd-detect-virt --vm --quiet
    return
  fi
  local product
  for product in /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor; do
    if [ -r "$product" ] && grep -Eqi 'kvm|qemu|virtualbox|vmware|hyper-v|xen|bochs|parallels' "$product"; then
      return 0
    fi
  done
  return 1
}

[ -f "$wallpaper" ] || exit 0

if is_vm; then
  # VM fix: waypaper 2.8 uses old hyprpaper IPC incompatible with hyprpaper 0.8.x,
  # and hyprpaper can be flaky on virtualized GPUs. Apply via waypaper, then
  # fall back to the hyprpaper 0.8+ IPC command.
  waypaper --wallpaper "$wallpaper" >/dev/null 2>&1 || true

  backend=""
  if [ -f "$config" ]; then
    backend="$(awk -F' = ' '/^backend[[:space:]]*=/{gsub(/[[:space:]]/, "", $2); print $2; exit}' "$config" 2>/dev/null || true)"
  fi

  if [ "$backend" = "hyprpaper" ] && command -v hyprctl >/dev/null 2>&1; then
    if ! pgrep -x hyprpaper >/dev/null 2>&1 && command -v hyprpaper >/dev/null 2>&1; then
      hyprpaper >/dev/null 2>&1 &
      disown 2>/dev/null || true
      sleep 1
    fi
    hyprctl hyprpaper wallpaper ",$wallpaper,cover" >/dev/null 2>&1 || true
  fi
else
  waypaper --restore >/dev/null 2>&1 || waypaper --wallpaper "$wallpaper" >/dev/null 2>&1 || true
fi
