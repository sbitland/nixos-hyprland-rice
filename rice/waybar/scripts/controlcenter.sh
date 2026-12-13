#!/usr/bin/env bash
#
# Toggle the Quickshell control center, starting the shell if it is not
# already running. Intended to be called from the Waybar module
# custom/controlcenter.

set -u

CONFIG="controlcenter"
TARGET="controlCenter"

if ! command -v qs >/dev/null 2>&1; then
  echo "controlcenter: quickshell (qs) not found in PATH" >&2
  exit 1
fi

try_toggle() {
  qs ipc -c "$CONFIG" call "$TARGET" toggle >/dev/null 2>&1
}

if try_toggle; then
  exit 0
fi

# The shell is not running yet: start it detached, then toggle once its IPC
# target is available.
qs -c "$CONFIG" -n -d >/dev/null 2>&1 || true

for _ in $(seq 1 30); do
  sleep 0.1
  if try_toggle; then
    exit 0
  fi
done

exit 1
