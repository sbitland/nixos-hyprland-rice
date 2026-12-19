#!/usr/bin/env python3
"""Print the focused Hyprland window title for Waybar, updating on events."""

import json
import os
import socket
import subprocess
import sys


def get_title():
    try:
        out = subprocess.check_output(
            ["hyprctl", "activewindow", "-j"],
            stderr=subprocess.DEVNULL,
            text=True,
        )
        data = json.loads(out or "{}")
        title = data.get("title") or ""
        if not isinstance(title, str):
            title = ""
        title = " ".join(title.split())
        return title if title else "Desktop"
    except Exception:
        return "Desktop"


def emit(title=None):
    if title is None:
        title = get_title()
    sys.stdout.write(title + "\n")
    sys.stdout.flush()


def socket_path():
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    if not runtime or not sig:
        return None
    return os.path.join(runtime, "hypr", sig, ".socket2.sock")


def main():
    emit()

    path = socket_path()
    if not path:
        # No Hyprland session info; keep the initial title.
        while True:
            subprocess.call(["sleep", "3600"])
        return

    # Events that can change the active/focused window title.
    triggers = (
        "activewindow>>",
        "activewindowv2>>",
        "windowtitle>>",
        "windowtitlev2>>",
        "closewindow>>",
        "openwindow>>",
        "movewindow>>",
        "workspace>>",
        "workspacev2>>",
        "focusedmon>>",
        "changefloatingmode>>",
        "fullscreen>>",
    )

    while True:
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.connect(path)
            buf = ""
            while True:
                chunk = s.recv(4096)
                if not chunk:
                    break
                buf += chunk.decode("utf-8", errors="replace")
                while "\n" in buf:
                    line, buf = buf.split("\n", 1)
                    if line.startswith(triggers):
                        emit()
            s.close()
        except Exception:
            pass

        # Socket disconnected/unavailable; retry after a short pause.
        try:
            subprocess.call(["sleep", "1"])
            emit()
        except Exception:
            break


if __name__ == "__main__":
    main()
