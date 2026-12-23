#!/bin/bash
# Mở lại dock, thanh trên, màn hình nền, icon bộ gõ V/EN và các script giao diện nếu chúng bị tắt.
B="$HOME/.local/bin"
# KillMode=process: tắt dock thì chỉ tắt dock, không kéo theo ứng dụng đã mở từ dock
run(){
  systemd-run --user --collect --quiet -p KillMode=process -E DISPLAY="$DISPLAY" ${XAUTHORITY:+-E XAUTHORITY="$XAUTHORITY"} "$@" 2>/dev/null \
    || setsid -f "$@" >/dev/null 2>&1 </dev/null
}
pkill -u "$USER" -f "^/usr/bin/python3 -I $B/plank-tu-chinh.py$"; sleep 1
pgrep -u "$USER" -x plank >/dev/null && pkill -u "$USER" -x plank; sleep 0.5
run "$B/plank-tu-chinh.py"
pgrep -u "$USER" -x xfce4-panel >/dev/null || run xfce4-panel
pgrep -u "$USER" -x xfdesktop >/dev/null || run xfdesktop
for s in phim-win-menu ten-ung-dung; do
  pgrep -u "$USER" -f "^/usr/bin/python3 -I $B/$s.py$" >/dev/null || run "$B/$s.py"
done
# Bộ gõ: phím Ctrl+Shift và icon V/EN (ibus không tự mở lại icon khi nó bị sập)
if [ -e "$HOME/.config/autostart/go-viet-anh.desktop" ]; then
  pgrep -u "$USER" -f "^/usr/bin/python3 -I $B/go-viet-anh.py$" >/dev/null || run "$B/go-viet-anh.py"
fi
U=/usr/libexec/ibus-ui-gtk3
if [ -x $U ] && pgrep -u "$USER" -x ibus-daemon >/dev/null && ! pgrep -u "$USER" -f "^$U" >/dev/null; then run $U; fi
exit 0
