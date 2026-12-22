#!/bin/bash
# Chạy mỗi lần đăng nhập XFCE: đặt hình nền tự đổi cho mọi màn hình, bật menu trên thanh trên và bo góc cửa sổ.
D="$HOME/.local/share/backgrounds/macOS"
first=$(find "$D" -maxdepth 1 -name '*.jpg' 2>/dev/null | sort | head -1)
if [ -n "$first" ]; then
  xrandr 2>/dev/null | awk '/ connected/{print $1}' | while read -r m; do
    for w in 0 1 2 3; do
      p="/backdrop/screen0/monitor$m/workspace$w"
      # đã đặt rồi thì thôi, để không ghi đè lựa chọn của người dùng
      xfconf-query -c xfce4-desktop -p "$p/backdrop-cycle-enable" >/dev/null 2>&1 && continue
      s(){ xfconf-query -c xfce4-desktop -p "$p/$1" -n -t "$2" -s "$3"; }
      s last-image string "$first"; s image-style int 5
      s backdrop-cycle-period int 1; s backdrop-cycle-timer uint 5
      s backdrop-cycle-random-order bool true; s backdrop-cycle-enable bool true
    done
  done
fi
# Chỉ bật menu ở đây, KHÔNG bật lúc cài: ứng dụng đang mở mà phải nạp thư viện này sẽ bị sập.
if [ -e /usr/share/glib-2.0/schemas/org.appmenu.gtk-module.gschema.xml ] && command -v xfce4-appmenu-plugin-enable >/dev/null; then
  [ "$(xfconf-query -c xsettings -p /Gtk/ShellShowsMenubar 2>/dev/null)" = true ] || xfce4-appmenu-plugin-enable
fi
# Bo tròn bốn góc cửa sổ bằng picom, nếu đang bật
if [ -e "${XDG_STATE_HOME:-$HOME/.local/state}/giao-dien-mac/picom-bat" ]; then "$HOME/.local/bin/mac-ui-hieu-ung.sh" bat; fi
exit 0
