#!/usr/bin/python3 -I
"""Các phím tắt kiểu Windows mà XFCE không có sẵn.
  phim-windows.py app N      Win+1..9: mở / chuyển tới ứng dụng thứ N trên dock
  phim-windows.py down       Win+Xuống: đang phóng to thì trả về cỡ cũ, không thì thu nhỏ
  phim-windows.py minimize   Win+M: thu nhỏ mọi cửa sổ
  phim-windows.py restore    Win+Shift+M: mở lại các cửa sổ đã thu nhỏ
  phim-windows.py monitor    bấm vào thông số trên thanh trên: mở / ẩn Mission Center
  phim-windows.py clipboard  Win+V: lịch sử clipboard (hỏi trước khi bật lần đầu)
"""
import os, re, shlex, subprocess, sys
import gi
gi.require_version("Gdk", "3.0"); gi.require_version("GdkX11", "3.0")
gi.require_version("Gtk", "3.0"); gi.require_version("Wnck", "3.0")
from gi.repository import Gdk, GdkX11, Gio, Gtk, Wnck

DOCK = ("net.launchpad.plank.dock.settings", "/net/launchpad/plank/docks/dock1/")


# Bản của người dùng đứng trước: bộ cài tạo nó để Mission Center vẽ bằng CPU và để dock nhận đúng cửa sổ
# (phím tắt, menu và dock phải cùng mở một tệp, nếu không dock hiện hai icon).
MONITORS = [os.path.expanduser("~/.local/share/applications/mission-center_mission-center.desktop"),
            "/var/lib/snapd/desktop/applications/mission-center_mission-center.desktop",
            "/var/lib/flatpak/exports/share/applications/io.missioncenter.MissionCenter.desktop",
            "/usr/share/applications/org.gnome.SystemMonitor.desktop",
            "/usr/share/applications/gnome-system-monitor.desktop",
            "/usr/share/applications/xfce4-taskmanager.desktop"]


def norm(s):
    return re.sub(r"[^a-z0-9]", "", (s or "").lower())


def windows(scr):
    ws = scr.get_active_workspace()
    return [w for w in scr.get_windows() if not w.is_skip_tasklist()
            and w.get_window_type() in (Wnck.WindowType.NORMAL, Wnck.WindowType.DIALOG)
            and (ws is None or w.is_on_workspace(ws))]


def now():
    return GdkX11.x11_get_server_time(Gdk.get_default_root_window())


def dock_app(scr, n):
    items = Gio.Settings.new_with_path(*DOCK).get_strv("dock-items")
    if n > len(items):
        return
    path = os.path.expanduser("~/.config/plank/dock1/launchers/" + items[n - 1])
    uri = next(l.split("=", 1)[1].strip() for l in open(path) if l.startswith("Launcher="))
    if uri.startswith("docklet://trash"):
        subprocess.Popen(["exo-open", "trash:///"]); return
    open_app(scr, uri)


def exe_name(info):
    """Tên chương trình trong dòng Exec, bỏ qua tiền tố kiểu "env BIEN=giatri"."""
    try:
        parts = shlex.split(info.get_commandline() or "")
    except ValueError:
        parts = []
    if parts and os.path.basename(parts[0]) == "env":
        parts.pop(0)
        while parts and re.match(r"-|[A-Za-z_][A-Za-z0-9_]*=", parts[0]):
            parts.pop(0)
    return os.path.basename(parts[0]) if parts else ""


def open_app(scr, uri):
    info = Gio.DesktopAppInfo.new_from_filename(Gio.File.new_for_uri(uri).get_path())
    names = {norm(info.get_startup_wm_class()), norm(exe_name(info)),
             norm(os.path.basename(uri).removesuffix(".desktop"))} - {""}
    allw = [w for w in scr.get_windows() if not w.is_skip_tasklist()]
    wins = sorted((w for w in allw if {norm(w.get_class_group_name()),
                   norm(w.get_class_instance_name())} & names), key=lambda w: w.get_xid())
    if not wins:
        info.launch([], Gdk.Display.get_default().get_app_launch_context()); return
    active = scr.get_active_window()
    if active in wins:
        if len(wins) == 1:
            active.minimize(); return
        target = wins[(wins.index(active) + 1) % len(wins)]
    else:
        target = next((w for w in reversed(scr.get_windows_stacked()) if w in wins), wins[0])
    if target.is_below():  # lỡ bật "Always Below" thì cửa sổ sẽ luôn bị che
        target.unmake_below()
    if target.get_workspace() and target.get_workspace() != scr.get_active_workspace():
        target.get_workspace().activate(now())
    target.activate(now())


def clipboard():
    if subprocess.run(["pgrep", "-u", str(os.getuid()), "-x", "xfce4-clipman"],
                      stdout=subprocess.DEVNULL).returncode == 0:
        subprocess.Popen(["xfce4-popup-clipman"]); return
    d = Gtk.MessageDialog(message_type=Gtk.MessageType.QUESTION, buttons=Gtk.ButtonsType.YES_NO,
                          text="Bật lịch sử clipboard?")
    d.format_secondary_text("Máy sẽ nhớ những gì bạn sao chép, kể cả mật khẩu, cho tới khi đăng xuất. "
                            "Sau khi bật, nhấn Win+V để xem lại và dán.")
    d.set_position(Gtk.WindowPosition.CENTER); d.set_keep_above(True)
    if d.run() == Gtk.ResponseType.YES:
        subprocess.run(["xfconf-query", "-c", "xfce4-panel", "-p", "/plugins/clipman/settings/save-on-quit",
                        "-n", "-t", "bool", "-s", "false"])
        subprocess.Popen(["xfce4-clipman"], start_new_session=True)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    Gtk.init([])
    if cmd == "clipboard":
        clipboard(); return
    scr = Wnck.Screen.get_default(); scr.force_update()
    if cmd == "app":
        dock_app(scr, int(sys.argv[2]))
    elif cmd == "monitor":
        path = next((p for p in MONITORS if os.path.exists(p)), None)
        if path:
            # Mission Center (GTK4) mặc định vẽ bằng card đồ họa. Khi card đang bận chạy mô hình AI, kênh vẽ có thể
            # hỏng và ứng dụng ghi lỗi vào log hàng trăm dòng mỗi giây. Vẽ bằng CPU là đủ, nhất là qua Remote Desktop.
            os.environ.setdefault("GSK_RENDERER", "cairo")
            open_app(scr, "file://" + path)
    elif cmd == "down":
        w = scr.get_active_window()
        if w and w in windows(scr):
            w.unmaximize() if w.is_maximized() else w.minimize()
    elif cmd == "minimize":
        for w in windows(scr):
            w.minimize()
    elif cmd == "restore":
        for w in reversed(windows(scr)):
            if w.is_minimized():
                w.unminimize(now())
    else:
        sys.exit(__doc__)
    Gdk.Display.get_default().sync()


main()
