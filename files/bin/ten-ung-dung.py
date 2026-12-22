#!/usr/bin/python3 -I
"""Ghi tên ứng dụng đang dùng để thanh trên hiện chữ đậm cạnh quả táo, như macOS."""
import fcntl, os, subprocess, sys
import gi
gi.require_version("Gtk", "3.0"); gi.require_version("Wnck", "3.0")
from gi.repository import GLib, Gtk, Wnck

RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
lock = open(RUN + "/ten-ung-dung%s.lock" % os.environ.get("DISPLAY", ""), "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    sys.exit(0)
NAMES = {"thunar": "Finder", "google-chrome": "", "com.microsoft.vscode": "Code", "code": "Code",
         "com.anthropic.claude": "", "missioncenter": "Mission Center", "xfce4-terminal": "Terminal",
         "xfce4-settings-manager": "System Settings", "org.xfce.mousepad": "TextEdit", "mousepad": "TextEdit",
         "xfdesktop": "Finder", "ve-may-nay.py": "Finder", "phim-windows.py": "Finder"}
SKIP = {"xfce4-panel", "plank", "whiskermenu", "wrapper-2.0", "launchpad.py"}
last = None


def update(scr, *_):
    global last
    w = scr.get_active_window()
    cls = (w.get_class_group_name() or w.get_name() or "") if w else ""
    if cls.lower() in SKIP:
        return
    # Claude, Chrome: menu của chúng đã có sẵn tên ở đầu, nên để trống cho khỏi lặp
    name = NAMES[cls.lower()] if cls.lower() in NAMES else cls.split(".")[-1].removeprefix("gnome-").removeprefix("xfce4-").replace("-", " ").replace("_", " ").title() or "Finder"
    if name != last:
        last = name
        with open(RUN + "/ten-ung-dung", "w") as f:
            f.write(name)
        subprocess.run(["xfce4-panel", "--plugin-event=genmon-24:refresh:bool:true"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


Gtk.init([])
scr = Wnck.Screen.get_default(); scr.force_update()
scr.connect("active-window-changed", update)
GLib.timeout_add(100, lambda: update(scr))
Gtk.main()
