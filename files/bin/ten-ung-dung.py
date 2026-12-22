#!/usr/bin/python3 -I
"""Trợ lý của thanh trên: ghi tên ứng dụng đang dùng (chữ đậm cạnh quả táo) và
đổi chữ thanh trên sang trắng/đen theo độ sáng của hình nền, như macOS."""
import fcntl, os, subprocess, sys
import gi
gi.require_version("Gdk", "3.0"); gi.require_version("Gtk", "3.0"); gi.require_version("Wnck", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Wnck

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
WHITE_APPLE = os.path.expanduser("~/.local/share/icons/hicolor/scalable/apps/mac-menu-trang.svg")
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


def xfconf(*a):
    r = subprocess.run(["xfconf-query", *a], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


def top_brightness(scr):
    """Độ sáng trung bình (0-255) của dải hình nền nằm dưới thanh trên; None nếu không đọc được."""
    try:
        from PIL import Image
        rows = dict(r for r in (l.split(None, 1) for l in xfconf("-c", "xfce4-desktop", "-lv").splitlines()) if len(r) == 2)
        ws = scr.get_active_workspace()
        if rows.get("/backdrop/single-workspace-mode", "true").strip() == "true":
            n = int(rows.get("/backdrop/single-workspace-number", "0").strip() or 0)
        else:
            n = ws.get_number() if ws else 0
        dpy = Gdk.Display.get_default()
        mon = dpy.get_primary_monitor() or dpy.get_monitor(0)
        tail = f"/workspace{n}/last-image"
        paths = sorted((k for k in rows if k.endswith(tail)), key=lambda k: f"/monitor{mon.get_model()}/" not in k)
        im = Image.open(rows[paths[0]].strip())
        im.draft("L", (im.width // 8, im.height // 8))  # JPEG: giải mã nhanh ở cỡ nhỏ
        geo = mon.get_geometry()
        bar = int(xfconf("-c", "xfce4-panel", "-p", "/panels/panel-1/size") or 30)
        k = max(geo.width / im.width, geo.height / im.height)  # hình nền phóng vừa kín màn hình
        x0, y0 = (im.width - geo.width / k) / 2, (im.height - geo.height / k) / 2
        px = im.crop((int(x0), int(y0), int(x0 + geo.width / k), int(y0 + bar / k) + 1)).convert("L").resize((1, 1), Image.BOX)
        return px.getpixel((0, 0))
    except Exception:
        return None


def recolor(scr):
    global pending
    pending = 0
    b = top_brightness(scr)
    if b is not None:
        dark = "true" if b < 135 else "false"  # nền tối -> thanh ở chế độ tối -> chữ trắng
        if xfconf("-c", "xfce4-panel", "-p", "/panels/dark-mode") != dark:
            xfconf("-c", "xfce4-panel", "-p", "/panels/dark-mode", "-n", "-t", "bool", "-s", dark)
        # Quả táo là ảnh vẽ sẵn, không tự đổi màu theo thanh: đổi sang bản trắng (install.sh tạo) khi nền tối
        icon = "mac-menu-trang" if dark == "true" and os.path.exists(WHITE_APPLE) else "start-here-symbolic"
        if xfconf("-c", "xfce4-panel", "-p", "/plugins/plugin-25/button-icon") != icon:
            xfconf("-c", "xfce4-panel", "-p", "/plugins/plugin-25/button-icon", "-n", "-t", "string", "-s", icon)
    return False


def recolor_soon(*_):
    global pending
    if not pending:
        pending = GLib.timeout_add(400, recolor, scr)


def on_xfconf(_c, _s, _p, _i, _sig, params):
    channel, prop = params.unpack()[:2]
    if (channel == "xfce4-desktop" and prop.endswith(("/last-image", "single-workspace-mode", "single-workspace-number"))) \
            or (channel == "xfce4-panel" and prop == "/panels/panel-1/size"):
        recolor_soon()


Gtk.init([])
pending = 0
scr = Wnck.Screen.get_default(); scr.force_update()
scr.connect("active-window-changed", update)
scr.connect("active-workspace-changed", recolor_soon)
Gdk.Screen.get_default().connect("size-changed", recolor_soon)
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.signal_subscribe("org.xfce.Xfconf", "org.xfce.Xfconf", "PropertyChanged", "/org/xfce/Xfconf", None,
                     Gio.DBusSignalFlags.NONE, on_xfconf)
recolor_soon()
GLib.timeout_add(100, lambda: update(scr))
Gtk.main()
