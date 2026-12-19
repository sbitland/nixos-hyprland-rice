#!/usr/bin/env bash
# Prints the currently focused window title for Waybar (Hyprland).
# Requires: hyprctl, jq

set -euo pipefail

if ! command -v hyprctl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
  echo "Desktop"
  exit 0
fi

title="$(hyprctl activewindow -j 2>/dev/null | jq -r '.title // empty' 2>/dev/null || true)"

if [ -z "$title" ] || [ "$title" = "null" ]; then
  echo "Desktop"
else
  # Trim and collapse whitespace for a clean single-line output.
  printf '%s\n' "$title" | tr '\n' ' ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//'
fi
