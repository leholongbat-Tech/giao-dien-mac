#!/usr/bin/python3 -I
"""Chạy dock Plank và khởi động lại nó mỗi khi màn hình đổi kích thước.

Plank không tự tính lại vị trí khi Remote Desktop đổi độ phân giải (PC <-> iPad),
nên dock bị lơ lửng giữa màn hình. Plank bị sập thì tự mở lại; chỉ thoát khi
người dùng tự tắt Plank (thoát bình thường).
"""
import fcntl, os, signal, subprocess, sys, time
import gi
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib

CMD = sys.argv[1:] or ["plank"]
WAIT_MS = 1500  # chờ màn hình đổi xong hẳn

lock = open(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"),
            "plank-tu-chinh%s.lock" % os.environ.get("DISPLAY", "").replace("/", "_")), "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    sys.exit(0)

Gdk.init([])
loop = GLib.MainLoop()
child = None
crashes = []
timer = 0


def start():
    global child
    child = subprocess.Popen(CMD)


def stop():
    child.terminate()
    try:
        child.wait(5)
    except subprocess.TimeoutExpired:
        child.kill()
        child.wait()


def restart():
    global timer
    timer = 0
    stop()
    start()
    return False


def changed(*_):
    global timer
    if timer:
        GLib.source_remove(timer)
    timer = GLib.timeout_add(WAIT_MS, restart)


def size():
    # Hỏi thẳng X server, không dùng giá trị Gdk nhớ sẵn
    g = screen.get_root_window().get_geometry()
    return g.width, g.height


def check():
    global last
    code = child.poll()
    if code == 0:
        loop.quit()
        return False
    if code is not None:  # bị sập: mở lại, tối đa 5 lần mỗi phút
        crashes[:] = [t for t in crashes if time.monotonic() - t < 60]
        if len(crashes) < 5:
            crashes.append(time.monotonic())
            print("plank thoát bất thường (%s), mở lại" % code, file=sys.stderr)
            start()
        return True
    now = size()
    if now != last:
        last = now
        changed()
    return True


def quit_all(*_):
    stop()
    loop.quit()
    return False


screen = Gdk.Screen.get_default()
screen.connect("size-changed", changed)
screen.connect("monitors-changed", changed)
try:
    from gi.repository import GLibUnix
    on_signal = GLibUnix.signal_add
except (ImportError, AttributeError):
    on_signal = GLib.unix_signal_add
for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
    on_signal(GLib.PRIORITY_DEFAULT, s, quit_all)
last = size()
start()
GLib.timeout_add_seconds(2, check)
loop.run()
