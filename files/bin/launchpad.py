#!/usr/bin/python3 -I
"""Launchpad: lưới ứng dụng toàn màn hình trên nền mờ. Gõ để tìm, Enter mở, Esc hoặc bấm chỗ trống để đóng."""
import fcntl, glob, os, signal, subprocess, sys, unicodedata
import gi
gi.require_version("Gdk", "3.0"); gi.require_version("Gtk", "3.0"); gi.require_version("Wnck", "3.0")
from gi.repository import Gdk, GdkPixbuf, Gio, GLib, Gtk, Wnck
from PIL import Image, ImageEnhance, ImageFilter

LOCK = os.environ.get("XDG_RUNTIME_DIR", "/tmp") + "/launchpad%s.lock" % os.environ.get("DISPLAY", "")
lock = open(LOCK, "a+")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:  # đang mở: bấm lần nữa thì đóng
    lock.seek(0); os.kill(int(lock.read()), signal.SIGTERM); sys.exit()
lock.truncate(0); lock.write(str(os.getpid())); lock.flush()
COLS, ROWS = 7, 5


def fold(s):
    return "".join(c for c in unicodedata.normalize("NFD", (s or "").lower().replace("đ", "d")) if not unicodedata.combining(c))


def wallpaper(scr):
    ws = scr.get_active_workspace()
    mon = Gdk.Display.get_default().get_monitor(0).get_model() or ""
    tail = f"/workspace{ws.get_number() if ws else 0}/last-image"
    rows = [l.split(None, 1) for l in subprocess.run(["xfconf-query", "-c", "xfce4-desktop", "-lv"],
            capture_output=True, text=True).stdout.splitlines()]
    rows = [r for r in rows if len(r) == 2 and r[0].endswith(tail)]
    rows.sort(key=lambda r: f"/monitor{mon}/" not in r[0])  # đúng màn hình đang dùng lên trước
    out = rows[0][1].strip() if rows else ""
    return out if os.path.isfile(out) else next(iter(sorted(glob.glob(os.path.expanduser(
        "~/.local/share/backgrounds/macOS/*.jpg")))), None)


class Pad(Gtk.Window):
    def __init__(self):
        super().__init__(title="Launchpad", decorated=False, skip_taskbar_hint=True, skip_pager_hint=True)
        scr = Wnck.Screen.get_default(); scr.force_update()
        geo = Gdk.Display.get_default().get_monitor(0).get_geometry()
        self.W, self.H = geo.width, geo.height
        self.icon = max(48, min(112, self.H // 13))
        over = Gtk.Overlay(); self.add(over)
        path = wallpaper(scr)
        if path:
            im = Image.open(path); im.draft("RGB", (960, 540)); im = im.convert("RGB")
            r = max(self.W / im.width, self.H / im.height)
            cw, ch = self.W / r, self.H / r
            im = im.crop((int((im.width - cw) / 2), int((im.height - ch) / 2), int((im.width + cw) / 2), int((im.height + ch) / 2)))
            im = ImageEnhance.Brightness(im.resize((self.W // 6, self.H // 6)).filter(ImageFilter.GaussianBlur(9))).enhance(.72)
            pb = GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(im.tobytes()), GdkPixbuf.Colorspace.RGB, False, 8,
                                                 im.width, im.height, im.width * 3)
            over.add(Gtk.Image.new_from_pixbuf(pb.scale_simple(self.W, self.H, GdkPixbuf.InterpType.BILINEAR)))
        box = Gtk.Box(orientation=1, spacing=self.H // 40)
        self.search = Gtk.SearchEntry(placeholder_text="Tìm kiếm", width_request=280, halign=Gtk.Align.CENTER, margin_top=self.H // 24)
        self.search.connect("search-changed", lambda *_: self.fill())
        self.search.connect("activate", lambda *_: self.shown and self.launch(self.shown[0]))
        box.pack_start(self.search, False, False, 0)
        self.stack = Gtk.Stack(transition_type=Gtk.StackTransitionType.SLIDE_LEFT_RIGHT, transition_duration=180)
        box.pack_start(self.stack, True, True, 0)
        self.dots = Gtk.Box(spacing=2, halign=Gtk.Align.CENTER, margin_bottom=self.H // 28)
        box.pack_start(self.dots, False, False, 0)
        over.add_overlay(box)
        self.apps = sorted((a for a in Gio.AppInfo.get_all() if a.should_show()), key=lambda a: fold(a.get_display_name()))
        self.keys = {a.get_id(): fold(" ".join([a.get_display_name(), a.get_executable() or ""] + list(a.get_keywords() or []))) for a in self.apps}
        self.page = 0; self.shown = []
        self.add_events(Gdk.EventMask.SCROLL_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK)
        self.connect("key-press-event", self.key); self.connect("scroll-event", self.scroll)
        self.connect("button-release-event", lambda *_: Gtk.main_quit()); self.connect("destroy", Gtk.main_quit)
        self.fill(); self.fullscreen(); self.set_keep_above(True); self.show_all(); self.search.grab_focus()
        self.seen = False
        self.connect("notify::is-active", self.focus)

    def focus(self, *_):
        if self.is_active():
            self.seen = True
        elif self.seen:
            Gtk.main_quit()

    def fill(self):
        for c in self.stack.get_children() + self.dots.get_children():
            c.destroy()
        q = fold(self.search.get_text()).split()
        self.shown = [a for a in self.apps if all(w in self.keys[a.get_id()] for w in q)]
        if q:  # tên khớp đầu chữ lên trước
            self.shown.sort(key=lambda a: not fold(a.get_display_name()).startswith(q[0]))
        n = COLS * ROWS
        self.pages = max(1, -(-len(self.shown) // n))
        for p in range(self.pages):
            g = Gtk.Grid(column_homogeneous=True, row_homogeneous=True, halign=Gtk.Align.CENTER, valign=Gtk.Align.START,
                         column_spacing=self.W // 40, row_spacing=self.H // 90)
            for i, a in enumerate(self.shown[p * n:(p + 1) * n]):
                g.attach(self.tile(a), i % COLS, i // COLS, 1, 1)
            self.stack.add_named(g, str(p))
            d = Gtk.Button(label="●", relief=Gtk.ReliefStyle.NONE); d.get_style_context().add_class("dot")
            d.connect("clicked", lambda _b, p=p: self.go(p)); self.dots.add(d)
        self.stack.show_all(); self.dots.show_all(); self.dots.set_opacity(1 if self.pages > 1 else 0)
        self.go(0)

    def tile(self, a):
        b = Gtk.Button(relief=Gtk.ReliefStyle.NONE); b.get_style_context().add_class("app")
        v = Gtk.Box(orientation=1, spacing=6, width_request=self.W // 11)
        im = Gtk.Image.new_from_gicon(a.get_icon() or Gio.ThemedIcon.new("application-x-executable"), Gtk.IconSize.DIALOG)
        im.set_pixel_size(self.icon); v.add(im)
        v.add(Gtk.Label(label=a.get_display_name(), ellipsize=3, max_width_chars=16))
        b.add(v); b.connect("clicked", lambda *_: self.launch(a)); return b

    def go(self, p):
        self.page = max(0, min(self.pages - 1, p)); self.stack.set_visible_child_name(str(self.page))
        for i, d in enumerate(self.dots.get_children()):
            d.set_opacity(1 if i == self.page else .4)

    def scroll(self, _w, e):
        ok, dx, dy = e.get_scroll_deltas()
        v = (dx + dy) if ok else {Gdk.ScrollDirection.UP: -1, Gdk.ScrollDirection.LEFT: -1}.get(e.direction, 1)
        if v and e.time - getattr(self, "last", 0) > 250:
            self.last = e.time; self.go(self.page + (1 if v > 0 else -1))
        return True

    def key(self, _w, e):
        if e.keyval == Gdk.KEY_Escape:
            self.search.set_text("") if self.search.get_text() else Gtk.main_quit(); return True
        if e.keyval in (Gdk.KEY_Page_Down, Gdk.KEY_Page_Up):
            self.go(self.page + (1 if e.keyval == Gdk.KEY_Page_Down else -1)); return True
        return False

    def launch(self, a):
        a.launch([], self.get_display().get_app_launch_context()); self.hide(); GLib.timeout_add(300, Gtk.main_quit)


GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, Gtk.main_quit)
css = Gtk.CssProvider()
css.load_from_data("""
.app { background: none; border: none; box-shadow: none; padding: 10px 4px; border-radius: 16px; }
.app:hover, .app:focus { background: rgba(255,255,255,.16); }
.app label { color: #fff; text-shadow: 0 1px 3px rgba(0,0,0,.6); font-weight: 500; }
.dot { background: none; border: none; box-shadow: none; padding: 0 3px; min-width: 0; min-height: 0; }
.dot label { color: #fff; font-size: 9pt; }
entry { background: rgba(255,255,255,.22); color: #fff; caret-color: #fff; border: 1px solid rgba(255,255,255,.35); border-radius: 9px; box-shadow: none; }
entry image { color: #fff; }
""".encode())
Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, 900)
Pad(); Gtk.main()
