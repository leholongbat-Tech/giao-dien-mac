#!/usr/bin/python3 -I
"""Nhấn rồi thả riêng Ctrl+Shift thì chuyển gõ Việt / Anh, như UniKey.

Chỉ lắng nghe, không giữ bàn phím, nên Ctrl+Shift+V, Ctrl+Shift+Esc... vẫn dùng bình thường.
Không ghi lại phím nào: chỉ nhớ "có phím khác được nhấn cùng Ctrl+Shift hay không".
    go-viet-anh.py          chạy nền trong phiên desktop (tự chạy khi đăng nhập)
    go-viet-anh.py --doi    chuyển Việt / Anh ngay
"""
import ctypes as C, fcntl, os, subprocess, sys

VIET, ANH = "Bamboo", "xkb:us::eng"


def switch():
    now = subprocess.run(["ibus", "engine"], capture_output=True, text=True).stdout.strip()
    subprocess.run(["ibus", "engine", ANH if now == VIET else VIET])
    # cập nhật ngay nút V/EN trên thanh trên (nếu có)
    subprocess.run(["xfce4-panel", "--plugin-event=genmon-27:refresh:bool:true"], capture_output=True)


if "--doi" in sys.argv:
    switch()
    sys.exit(0)

lock = open(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"),
            "go-viet-anh%s.lock" % os.environ.get("DISPLAY", "").replace("/", "_")), "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    sys.exit(0)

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

CTRL, SHIFT = {0xFFE3, 0xFFE4}, {0xFFE1, 0xFFE2}   # trái, phải
held = {}          # mã phím -> ký hiệu phím đang giữ
ready = False      # đang giữ đúng một Ctrl và một Shift, chưa có phím nào khác
ev = Event()
while True:
    x.XNextEvent(d, C.byref(ev))
    if ev.type == 34:  # đổi bố cục bàn phím (ví dụ nối lại Remote Desktop)
        x.XRefreshKeyboardMapping(C.byref(ev)); held.clear(); ready = False
        continue
    if ev.type != 35 or ev.cookie.extension != op.value or not x.XGetEventData(d, C.byref(ev)):
        continue
    raw = C.cast(ev.cookie.data, C.POINTER(Raw)).contents
    kind, code = raw.evtype, raw.detail
    x.XFreeEventData(d, C.byref(ev))
    if kind == BUTTON_DOWN:
        ready = False
    elif kind == KEY_DOWN:
        if code in held:      # lặp phím khi giữ lâu
            continue
        held[code] = x.XkbKeycodeToKeysym(d, code, 0, 0)
        keys = set(held.values())
        ready = len(held) == 2 and bool(keys & CTRL) and bool(keys & SHIFT)
    elif kind == KEY_UP:
        held.pop(code, None)
        if ready:
            ready = False
            switch()
