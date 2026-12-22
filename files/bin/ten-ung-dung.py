#!/usr/bin/python3 -I
"""Trợ lý của thanh trên: ghi tên ứng dụng đang dùng (chữ đậm cạnh quả táo), đổi chữ thanh trên
sang trắng/đen theo độ sáng của hình nền, và ẩn gạch chân phím tắt trong menu, như macOS."""
import ctypes as C, fcntl, os, subprocess, sys
import gi
gi.require_version("Gdk", "3.0"); gi.require_version("Gtk", "3.0"); gi.require_version("Wnck", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Wnck

RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
lock = open(RUN + "/ten-ung-dung%s.lock" % os.environ.get("DISPLAY", ""), "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    sys.exit(0)
NAMES = {"thunar": "Finder", "google-chrome": "Google Chrome", "com.microsoft.vscode": "Code", "code": "Code",
         "com.anthropic.claude": "Claude", "missioncenter": "Mission Center", "xfce4-terminal": "Terminal",
         "xfce4-settings-manager": "System Settings", "org.xfce.mousepad": "TextEdit", "mousepad": "TextEdit",
         "xfdesktop": "Finder", "ve-may-nay.py": "Finder", "phim-windows.py": "Finder"}
WHITE_APPLE = os.path.expanduser("~/.local/share/icons/hicolor/scalable/apps/mac-menu-trang.svg")
SKIP = {"xfce4-panel", "plank", "whiskermenu", "wrapper-2.0", "launchpad.py"}
last = None


def has_own_menu(w):
    """Cửa sổ tự đưa menu lên thanh trên qua D-Bus (Chrome, Claude, VS Code, GitHub Desktop…)?
    Với các cửa sổ này, menu trên thanh đã có sẵn tên ứng dụng ở đầu."""
    try:
        r = bus.call_sync("com.canonical.AppMenu.Registrar", "/com/canonical/AppMenu/Registrar",
                          "com.canonical.AppMenu.Registrar", "GetMenuForWindow", GLib.Variant("(u)", (w.get_xid(),)),
                          None, Gio.DBusCallFlags.NO_AUTO_START, 300, None).unpack()
        return bool(r[0])
    except Exception:
        return False


def update(scr, *_):
    global last
    w = scr.get_active_window()
    cls = (w.get_class_group_name() or w.get_name() or "") if w else ""
    if cls.lower() in SKIP:
        return
    if w and has_own_menu(w):
        name = ""  # để trống cho khỏi lặp tên
    else:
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
        dark = b < 135  # nền tối -> chữ trắng
        # Màu thanh nằm trong hai "key theme" của GTK: đổi tên là thanh đổi màu ngay, còn menu thả xuống
        # và các ứng dụng khác vẫn nền sáng. Chỉ đổi khi tệp có thật: tên sai sẽ làm GTK nạp theme mặc định.
        theme = "Mac-Thanh-Toi" if dark else "Mac-Thanh-Sang"
        now = xfconf("-c", "xsettings", "-p", "/Gtk/KeyThemeName")
        if os.path.exists(os.path.expanduser(f"~/.themes/{theme}/gtk-3.0/gtk-keys.css")) \
                and now != theme and (now in ("", "Default") or now.startswith("Mac-Thanh-")):
            xfconf("-c", "xsettings", "-p", "/Gtk/KeyThemeName", "-n", "-t", "string", "-s", theme)
        if xfconf("-c", "xfce4-panel", "-p", "/panels/dark-mode") == "true":  # bản cũ dùng chế độ tối của thanh
            xfconf("-c", "xfce4-panel", "-p", "/panels/dark-mode", "-s", "false")
        # Quả táo là ảnh vẽ sẵn, không tự đổi màu theo thanh: đổi sang bản trắng (install.sh tạo) khi nền tối
        icon = "mac-menu-trang" if dark and os.path.exists(WHITE_APPLE) else "start-here-symbolic"
        if xfconf("-c", "xfce4-panel", "-p", "/plugins/plugin-25/button-icon") != icon:
            xfconf("-c", "xfce4-panel", "-p", "/plugins/plugin-25/button-icon", "-n", "-t", "string", "-s", icon)
    return False


class XKeyEvent(C.Structure):
    _fields_ = [("type", C.c_int), ("serial", C.c_ulong), ("send_event", C.c_int), ("display", C.c_void_p),
                ("window", C.c_ulong), ("root", C.c_ulong), ("subwindow", C.c_ulong), ("time", C.c_ulong),
                ("x", C.c_int), ("y", C.c_int), ("x_root", C.c_int), ("y_root", C.c_int),
                ("state", C.c_uint), ("keycode", C.c_uint), ("same_screen", C.c_int)]


def hide_mnemonics():
    """Ẩn gạch chân (F̲ile, E̲dit) trong menu trên thanh trên. GTK chỉ ẩn gạch chân của một cửa sổ khi
    cửa sổ đó nhận tín hiệu nhả phím Alt; plugin nằm trong thanh không bao giờ nhận, nên gửi giúp một lần
    cho từng plugin của thanh. Không ảnh hưởng tới bàn phím hay ứng dụng khác."""
    try:
        x = C.CDLL("libX11.so.6")
        x.XOpenDisplay.restype = C.c_void_p
        x.XInternAtom.argtypes = [C.c_void_p, C.c_char_p, C.c_int]; x.XInternAtom.restype = C.c_ulong
        x.XDefaultRootWindow.argtypes = [C.c_void_p]; x.XDefaultRootWindow.restype = C.c_ulong
        x.XStringToKeysym.argtypes = [C.c_char_p]; x.XStringToKeysym.restype = C.c_ulong
        x.XKeysymToKeycode.argtypes = [C.c_void_p, C.c_ulong]; x.XKeysymToKeycode.restype = C.c_ubyte
        x.XQueryTree.argtypes = [C.c_void_p, C.c_ulong, C.POINTER(C.c_ulong), C.POINTER(C.c_ulong),
                                 C.POINTER(C.POINTER(C.c_ulong)), C.POINTER(C.c_uint)]
        x.XGetWindowProperty.argtypes = [C.c_void_p, C.c_ulong, C.c_ulong, C.c_long, C.c_long, C.c_int, C.c_ulong,
                                         C.POINTER(C.c_ulong), C.POINTER(C.c_int), C.POINTER(C.c_ulong),
                                         C.POINTER(C.c_ulong), C.POINTER(C.c_void_p)]
        x.XSendEvent.argtypes = [C.c_void_p, C.c_ulong, C.c_int, C.c_long, C.c_void_p]
        x.XFree.argtypes = [C.c_void_p]; x.XCloseDisplay.argtypes = [C.c_void_p]; x.XFlush.argtypes = [C.c_void_p]
        x.XSetErrorHandler(XERR)  # cửa sổ có thể biến mất giữa chừng: bỏ qua lỗi thay vì thoát
        d = x.XOpenDisplay(None)
        if not d:
            return False
        embed, root = x.XInternAtom(d, b"_XEMBED_INFO", 0), x.XDefaultRootWindow(d)
        alt = x.XKeysymToKeycode(d, x.XStringToKeysym(b"Alt_L"))

        def children(w):
            r, p, kids, n = C.c_ulong(), C.c_ulong(), C.POINTER(C.c_ulong)(), C.c_uint()
            if not x.XQueryTree(d, w, C.byref(r), C.byref(p), C.byref(kids), C.byref(n)):
                return []
            out = [kids[i] for i in range(n.value)]
            if kids:
                x.XFree(kids)
            return out

        def is_plug(w):  # cửa sổ của một plugin nhúng trong thanh
            t, f, n, left, data = C.c_ulong(), C.c_int(), C.c_ulong(), C.c_ulong(), C.c_void_p()
            x.XGetWindowProperty(d, w, embed, 0, 2, 0, 0, C.byref(t), C.byref(f), C.byref(n), C.byref(left), C.byref(data))
            if data:
                x.XFree(data)
            return t.value != 0

        todo = [w.get_xid() for w in scr.get_windows() if (w.get_class_group_name() or "").lower() == "xfce4-panel"]
        seen = 0
        while todo and seen < 2000:
            w = todo.pop(); seen += 1
            if is_plug(w):
                buf = (C.c_char * 192)()
                ev = XKeyEvent.from_buffer(buf)
                ev.type, ev.display, ev.window, ev.root, ev.state, ev.keycode, ev.same_screen = 3, d, w, root, 8, alt, 1
                x.XSendEvent(d, w, 0, 0, buf)  # 3 = KeyRelease, 8 = Alt đang giữ
            todo.extend(children(w))
        x.XFlush(d); x.XCloseDisplay(d)
    except Exception:
        pass
    return False


XERR = C.CFUNCTYPE(C.c_int, C.c_void_p, C.c_void_p)(lambda *_: 0)


def on_panel(*_):
    # Thanh vừa (khởi động) xong: chờ plugin nạp rồi ẩn gạch chân, làm lại một lần nữa cho plugin nạp chậm
    GLib.timeout_add(2500, hide_mnemonics)
    GLib.timeout_add(9000, hide_mnemonics)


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
# Ứng dụng vừa mở đăng ký menu chậm hơn lúc cửa sổ hiện ra: xem lại sau một lát và khi có đăng ký mới
scr.connect("active-window-changed", lambda *_: GLib.timeout_add(1500, lambda: update(scr) and False))
scr.connect("active-workspace-changed", recolor_soon)
Gdk.Screen.get_default().connect("size-changed", recolor_soon)
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.signal_subscribe("org.xfce.Xfconf", "org.xfce.Xfconf", "PropertyChanged", "/org/xfce/Xfconf", None,
                     Gio.DBusSignalFlags.NONE, on_xfconf)
for sig in ("WindowRegistered", "WindowUnregistered"):
    bus.signal_subscribe(None, "com.canonical.AppMenu.Registrar", sig, "/com/canonical/AppMenu/Registrar", None,
                         Gio.DBusSignalFlags.NONE, lambda *_: GLib.timeout_add(200, lambda: update(scr) and False))
Gio.bus_watch_name(Gio.BusType.SESSION, "org.xfce.Panel", Gio.BusNameWatcherFlags.NONE, on_panel, None)
recolor_soon()
GLib.timeout_add(100, lambda: update(scr))
Gtk.main()
