#!/usr/bin/env bash
# Show a Quickshell OSD popup (volume|brightness), starting the OSD shell if
# needed. Used by Hyprland keybinds so the popup works even before autostart.
set -u

CONFIG="osd"
TARGET="osd"
ACTION="${1:-}"

case "$ACTION" in
  volume|brightness) ;;
  *) echo "usage: osd.sh volume|brightness" >&2; exit 2 ;;
esac

if ! command -v qs >/dev/null 2>&1; then
  exit 1
fi

try_show() {
  if [ "$ACTION" = "volume" ]; then
    qs ipc -c "$CONFIG" call "$TARGET" showVolume >/dev/null 2>&1
  else
    qs ipc -c "$CONFIG" call "$TARGET" showBrightness >/dev/null 2>&1
  fi
}

if try_show; then
  exit 0
fi

qs -c "$CONFIG" -n -d >/dev/null 2>&1 || true
for _ in $(seq 1 20); do
  sleep 0.1
  if try_show; then
    exit 0
  fi
done
exit 1
