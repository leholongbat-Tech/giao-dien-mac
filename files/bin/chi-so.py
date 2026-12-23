#!/usr/bin/python3 -IS
"""Thông số nhỏ cho thanh trên (tiện ích Generic Monitor của XFCE): chi-so.py cpu|ram|gpu|net|app|go"""
import glob, os, subprocess, sys, time

kind = sys.argv[1]
if kind == "app":  # tên ứng dụng đang dùng, do ten-ung-dung.py ghi
    from xml.sax.saxutils import escape
    try:
        name = open(os.environ.get("XDG_RUNTIME_DIR", "/tmp") + "/ten-ung-dung").read()
    except OSError:
        name = "Finder"
    print(f"<txt><b>{escape(name)}</b></txt><txtclick>xfdesktop --windowlist</txtclick><tool>Danh sách cửa sổ</tool>")
    sys.exit()
if kind == "go":  # nút chuyển gõ Việt / Anh, chạm được từ bàn phím ảo iPad
    try:
        viet = subprocess.run(["ibus", "engine"], capture_output=True, text=True, timeout=2).stdout.strip() == "Bamboo"
    except (OSError, subprocess.TimeoutExpired):
        viet = False
    name, color, tip = ("VI", "#d70015", "Đang gõ tiếng Việt") if viet else ("EN", "#0067c0", "Đang gõ tiếng Anh")
    click = os.path.expanduser("~/.local/bin/go-viet-anh.py --doi")
    print(f'<txt><span background="{color}" foreground="#ffffff" weight="bold" size="13pt">  {name}  </span></txt>'
          f"<txtclick>{click}</txtclick><tool>{tip}. Bấm để chuyển</tool>")
    sys.exit()
STATE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "chi-so-" + kind)
CLICK = os.path.expanduser("~/.local/bin/phim-windows.py monitor")


def delta(read):
    """Trả về (giá trị trước, giá trị giờ), nhớ giữa các lần chạy."""
    try:
        old = [float(v) for v in open(STATE).read().split()]
    except (OSError, ValueError):
        old = []
    new = read()
    if len(old) != len(new):
        old = new; time.sleep(0.3); new = read()
    with open(STATE, "w") as f:
        f.write(" ".join(map(repr, new)))
    return old, new


def cpu():
    def read():
        v = [int(i) for i in open("/proc/stat").readline().split()[1:9]]
        return [float(sum(v)), float(v[3] + v[4])]
    a, b = delta(read)
    pct = round(100 * (1 - (b[1] - a[1]) / max(b[0] - a[0], 1)))
    temp = ""
    for n in glob.glob("/sys/class/hwmon/hwmon*/name"):
        if open(n).read().strip() in ("k10temp", "coretemp"):
            temp = str(round(int(open(os.path.dirname(n) + "/temp1_input").read()) / 1000))
            break
    load = open("/proc/loadavg").read().split()[0]
    return pct, f"{pct}%" + (f" {temp}°" if temp else ""), \
        f"CPU: {pct}%\nNhiệt độ: {temp or '?'}°C\nTải trung bình 1 phút: {load}"


def ram():
    m = {l.split(":")[0]: int(l.split()[1]) for l in open("/proc/meminfo")}
    used = m["MemTotal"] - m["MemAvailable"]
    pct = round(100 * used / m["MemTotal"])
    g = 1048576
    return pct, f"{pct}%", (f"RAM: {used / g:.1f} / {m['MemTotal'] / g:.1f} GiB\n"
                                    f"Swap: {(m['SwapTotal'] - m['SwapFree']) / g:.1f} / {m['SwapTotal'] / g:.1f} GiB")


def gpu():
    q = "utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,name"
    o = subprocess.run(["nvidia-smi", "--query-gpu=" + q, "--format=csv,noheader,nounits"],
                       capture_output=True, text=True, timeout=2).stdout.splitlines()[0].split(", ")
    o[0], o[1] = str(round(float(o[0]))), str(round(float(o[1])))
    vram = round(100 * float(o[2]) / float(o[3]))
    return int(o[0]), f"{o[0]}% {o[1]}°", (
        f"{o[5]}\nGPU: {o[0]}%   Nhiệt độ: {o[1]}°C   Điện: {float(o[4]):.0f} W\n"
        f"VRAM: {float(o[2]) / 1024:.1f} / {float(o[3]) / 1024:.1f} GiB ({vram}%)")


def net():
    dev = next(l.split()[0] for l in open("/proc/net/route") if l.split()[1] == "00000000")

    def read():
        base = f"/sys/class/net/{dev}/statistics/"
        return [time.time(), float(open(base + "rx_bytes").read()), float(open(base + "tx_bytes").read())]
    a, b = delta(read)
    t = max(b[0] - a[0], 0.1)

    def fmt(v):
        k = max(v, 0) / t / 1024
        return f"{k:.0f}K" if k < 1000 else f"{k / 1024:.1f}M"
    dn, up = fmt(b[1] - a[1]), fmt(b[2] - a[2])
    return 0, f"↓{dn}", f"Mạng ({dev})\nTải xuống: {dn}B/s\nTải lên: {up}B/s"


try:
    level, text, tip = {"cpu": cpu, "ram": ram, "gpu": gpu, "net": net}[kind]()
except Exception as e:
    level, text, tip = 0, "–", f"{kind.upper()}: không đọc được ({type(e).__name__})"
color = ' foreground="#d70015" weight="bold"' if level >= 90 else ""
print(f"<icon>chi-so-{kind}-symbolic</icon><iconclick>{CLICK}</iconclick>"
      f'<txt><span font_features="tnum"{color}>{text}   </span></txt><txtclick>{CLICK}</txtclick>'
      f"<tool>{tip}\nBấm để mở / ẩn Mission Center</tool>")
