#!/usr/bin/python3 -I
"""Nhấn rồi thả riêng phím Win thì mở menu ứng dụng, như Windows.

Chỉ lắng nghe, không giữ bàn phím (giao Super_L cho XFCE sẽ làm hỏng Win+Trái/Phải/Lên).
Không ghi lại phím nào: chỉ nhớ "có phím khác được nhấn cùng Win hay không".
"""
import ctypes as C, fcntl, os, signal, subprocess, sys

CMD = sys.argv[1:] or ["xfce4-popup-whiskermenu", "--center"]
lock = open(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"),
            "phim-win-menu%s.lock" % os.environ.get("DISPLAY", "").replace("/", "_")), "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    sys.exit(0)

signal.signal(signal.SIGCHLD, signal.SIG_IGN)  # không để lại tiến trình zombie
x, xi = C.CDLL("libX11.so.6"), C.CDLL("libXi.so.6")
P, I, UL = C.c_void_p, C.c_int, C.c_ulong


class Mask(C.Structure):
    _fields_ = [("deviceid", I), ("mask_len", I), ("mask", C.POINTER(C.c_ubyte))]


class Cookie(C.Structure):
    _fields_ = [("type", I), ("serial", UL), ("send_event", I), ("display", P),
                ("extension", I), ("evtype", I), ("cookie", C.c_uint), ("data", P)]


class Event(C.Union):
    _fields_ = [("type", I), ("cookie", Cookie), ("pad", C.c_long * 24)]


class Raw(C.Structure):
    _fields_ = [("type", I), ("serial", UL), ("send_event", I), ("display", P), ("extension", I),
                ("evtype", I), ("time", UL), ("deviceid", I), ("sourceid", I), ("detail", I)]


x.XOpenDisplay.restype = P
x.XDefaultRootWindow.argtypes, x.XDefaultRootWindow.restype = [P], UL
x.XQueryExtension.argtypes = [P, C.c_char_p, P, P, P]
x.XNextEvent.argtypes = [P, P]
x.XGetEventData.argtypes = x.XFreeEventData.argtypes = [P, P]
x.XRefreshKeyboardMapping.argtypes = [P]
x.XkbKeycodeToKeysym.argtypes, x.XkbKeycodeToKeysym.restype = [P, C.c_ubyte, I, I], UL
xi.XIQueryVersion.argtypes = [P, P, P]
xi.XISelectEvents.argtypes = [P, UL, P, I]

d = x.XOpenDisplay(None)
if not d:
    sys.exit("không mở được màn hình")
op, a, b = I(), I(), I()
if not x.XQueryExtension(d, b"XInputExtension", C.byref(op), C.byref(a), C.byref(b)):
    sys.exit("thiếu XInput")
major, minor = I(2), I(2)
xi.XIQueryVersion(d, C.byref(major), C.byref(minor))
KEY_DOWN, KEY_UP, BUTTON_DOWN = 13, 14, 15
bits = (C.c_ubyte * 4)()
for e in (KEY_DOWN, KEY_UP, BUTTON_DOWN):
    bits[e >> 3] |= 1 << (e & 7)
m = Mask(1, 4, bits)  # 1 = mọi thiết bị chính
xi.XISelectEvents(d, x.XDefaultRootWindow(d), C.byref(m), 1)

WIN = {0xFFEB, 0xFFEC}  # Super_L, Super_R
held = set()
alone = False
ev = Event()
while True:
    x.XNextEvent(d, C.byref(ev))
    if ev.type == 34:  # đổi bố cục bàn phím (ví dụ nối lại Remote Desktop)
        x.XRefreshKeyboardMapping(C.byref(ev)); held.clear(); alone = False
        continue
    if ev.type != 35 or ev.cookie.extension != op.value or not x.XGetEventData(d, C.byref(ev)):
        continue
    raw = C.cast(ev.cookie.data, C.POINTER(Raw)).contents
    kind, code = raw.evtype, raw.detail
    x.XFreeEventData(d, C.byref(ev))
    if kind == BUTTON_DOWN:
        alone = False
    elif kind == KEY_DOWN:
        if x.XkbKeycodeToKeysym(d, code, 0, 0) in WIN and held <= {code}:
            if code not in held:  # bỏ qua lặp phím khi giữ lâu
                alone = True
        else:
            alone = False
        held.add(code)
    elif kind == KEY_UP:
        held.discard(code)
        if alone and x.XkbKeycodeToKeysym(d, code, 0, 0) in WIN:
            subprocess.Popen(CMD, start_new_session=True)
        if not held:
            alone = False
