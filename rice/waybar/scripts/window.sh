#!/usr/bin/env bash
# Prints the currently focused window title for Waybar (Hyprland).

set -euo pipefail

title=""

if command -v hyprctl >/dev/null 2>&1; then
  if command -v jq >/dev/null 2>&1; then
    title="$(hyprctl activewindow -j 2>/dev/null | jq -r '.title // empty' 2>/dev/null || true)"
  elif command -v python3 >/dev/null 2>&1; then
    title="$(hyprctl activewindow -j 2>/dev/null | python3 -c 'import json,sys
try:
    d=json.load(sys.stdin)
    t=d.get("title") or ""
    if isinstance(t,str):
        print(t)
except Exception:
    pass' 2>/dev/null || true)"
  else
    # Fallback: extract "title": "..." from hyprctl output without jq/python.
    title="$(hyprctl activewindow 2>/dev/null | sed -n 's/^[[:space:]]*title:[[:space:]]*//p' | head -n1 || true)"
  fi
fi

# Normalize whitespace / nulls.
title="$(printf '%s' "$title" | tr '\n' ' ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//')"

if [ -z "$title" ] || [ "$title" = "null" ]; then
  echo "Desktop"
else
  printf '%s\n' "$title"
fi
