#!/usr/bin/python3 -I
"""Cửa sổ "Giới thiệu về máy này" kiểu macOS."""
import os, platform, subprocess
import gi
gi.require_version("Gdk", "3.0"); gi.require_version("Gtk", "3.0")
from gi.repository import Gdk, Gtk


def sh(*a):
    try:
        return subprocess.run(a, capture_output=True, text=True, timeout=3).stdout.strip()
    except Exception:
        return ""


cpu = next(l.split(":")[1].strip() for l in open("/proc/cpuinfo") if l.startswith("model name"))
mem = round(int(open("/proc/meminfo").readline().split()[1]) / 1048576)
osn = dict(l.rstrip().split("=", 1) for l in open("/etc/os-release") if "=" in l)["PRETTY_NAME"].strip('"')
st = os.statvfs("/")
rows = [("Chip", cpu.replace(" 16-Core Processor", "")), ("Đồ họa", sh("nvidia-smi", "--query-gpu=name", "--format=csv,noheader")),
        ("Bộ nhớ", f"{mem} GB"), ("Ổ đĩa", f"{st.f_bavail * st.f_frsize / 1e9:.0f} GB trống / {st.f_blocks * st.f_frsize / 1e9:.0f} GB"),
        ("Hệ điều hành", osn), ("Nhân", platform.release())]
css = Gtk.CssProvider()
css.load_from_data(b".t{font-size:20pt;font-weight:700} .k{font-weight:600} .v{opacity:.75}")
Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, 800)
w = Gtk.Window(title="Giới thiệu về máy này", resizable=False, window_position=Gtk.WindowPosition.CENTER, icon_name="computer")
w.set_titlebar(Gtk.HeaderBar(show_close_button=True, title=""))
b = Gtk.Box(orientation=1, spacing=8, margin=28, margin_top=6)
b.add(Gtk.Image(icon_name="computer", pixel_size=128))
t = Gtk.Label(label=platform.node()); t.get_style_context().add_class("t"); b.add(t)
g = Gtk.Grid(column_spacing=12, row_spacing=6, margin_top=10, halign=Gtk.Align.CENTER)
for i, (k, v) in enumerate(r for r in rows if r[1]):
    a, c = Gtk.Label(label=k, xalign=1), Gtk.Label(label=v, xalign=0, selectable=False)
    a.get_style_context().add_class("k"); c.get_style_context().add_class("v")
    g.attach(a, 0, i, 1, 1); g.attach(c, 1, i, 1, 1)
b.add(g)
w.add(b); w.connect("destroy", Gtk.main_quit); w.show_all(); Gtk.main()
