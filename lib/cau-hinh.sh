# Các cài đặt XFCE. install.sh nạp file này; không chạy trực tiếp.
B="$HOME/.local/bin"
q(){ xfconf-query -c "$1" -p "$2" -n -t "$3" -s "$4"; }
r(){ xfconf-query -c "$1" -p "$2" -r 2>/dev/null || true; }

cau_hinh_giao_dien(){
  q xsettings /Net/ThemeName string WhiteSur-Light
  q xsettings /Net/IconThemeName string WhiteSur-light
  q xsettings /Gtk/CursorThemeName string WhiteSur-cursors
  q xsettings /Gtk/CursorThemeSize int 24
  q xsettings /Gtk/FontName string "Inter 10"
  q xsettings /Gtk/DecorationLayout string "close,minimize,maximize:"
  q xsettings /Gtk/DialogsUseHeader bool true
  # Màu thanh trên; ten-ung-dung.py tự đổi sang Mac-Thanh-Toi khi hình nền tối
  # (không đụng tới nếu bạn đang dùng bộ phím GTK riêng, ví dụ Emacs)
  case "$(xfconf-query -c xsettings -p /Gtk/KeyThemeName 2>/dev/null || true)" in
    ""|Default|Mac-Thanh-*) q xsettings /Gtk/KeyThemeName string Mac-Thanh-Sang;;
    *) canh_bao "đang dùng bộ phím GTK riêng: chữ trên thanh trên sẽ không tự đổi màu theo hình nền.";;
  esac
  q xfwm4 /general/theme string WhiteSur-Light
  q xfwm4 /general/button_layout string "CHM|"
  q xfwm4 /general/title_alignment string center
  q xfwm4 /general/title_font string "Inter Semi-Bold 10"
  q xfwm4 /general/use_compositing bool true
  q xfwm4 /general/show_dock_shadow bool false
  q xfwm4 /general/show_popup_shadow bool true
  q xfwm4 /general/shadow_opacity int 65
  q xfwm4 /general/shadow_delta_y int 2
  q xfwm4 /general/cycle_minimized bool true
  q thunar /misc-use-csd bool true
  q thunar /last-menubar-visible bool true
  q thunar /last-location-bar string ThunarLocationButtons
  local k; for k in home filesystem trash; do q xfce4-desktop "/desktop-icons/file-icons/show-$k" bool false; done
  # Đang cài trong phiên Remote Desktop (xrdp): tắt chuyển động. Chrome đọc cài đặt này lúc mở và bỏ cuộn mượt,
  # nên mỗi nấc lăn chuột chỉ vẽ lại 1 lần thay vì khoảng 10 (đo với Chrome: phần màn hình phải vẽ lại giảm khoảng 8 lần).
  # Chỉ đặt ở lần cài đầu, các lần sau giữ lựa chọn của người dùng.
  if [ -n "${XRDP_SESSION:-}" ] && [ ! -e "$STATE/chuyen-dong-da-dat" ]; then
    q xsettings /Gtk/EnableAnimations bool false
    : > "$STATE/chuyen-dong-da-dat"
  fi
}

# Mission Center (GTK4) mặc định vẽ bằng card đồ họa. Khi card đang bận, ví dụ chạy mô hình AI, kênh vẽ có thể hỏng
# và nó ghi lỗi vào log hàng trăm dòng mỗi giây. Tạo bản .desktop của người dùng (cùng tên nên menu, Launchpad và
# ô tìm kiếm tự dùng bản này) để nó vẽ bằng CPU; phím tắt và thanh trên đi qua phim-windows.py, cũng vẽ bằng CPU.
# Dock nhận cửa sổ đang chạy theo bản của snap, trừ khi chương trình mang BAMF_DESKTOP_FILE_HINT: đặt biến đó trỏ về
# bản mới, rồi dock ghim bản mới (xem giam_sat_ghim), để bấm icon trên dock cũng vẽ bằng CPU mà không ra hai icon.
# Bản người dùng tự tạo, không có dấu của bộ này, thì để nguyên.
GIAM_SAT_SNAP=/var/lib/snapd/desktop/applications/mission-center_mission-center.desktop
GIAM_SAT_MOI="$HOME/.local/share/applications/mission-center_mission-center.desktop"
cau_hinh_giam_sat(){
  local dau="BAMF_DESKTOP_FILE_HINT=$GIAM_SAT_MOI "
  [ -e "$GIAM_SAT_SNAP" ] || return 0
  if [ -e "$GIAM_SAT_MOI" ] && ! grep -q '^X-Giao-Dien-Mac=true' "$GIAM_SAT_MOI"; then return 0; fi
  # Thư mục nhà có ký tự lạ (dấu cách…) thì không viết được vào dòng Exec một cách an toàn: bỏ dấu, dock ghim bản của snap
  case "$GIAM_SAT_MOI" in *[!A-Za-z0-9_./@+-]*) dau="";; esac
  sed -E "s|^Exec=(env )?|Exec=env ${dau}GSK_RENDERER=cairo |; /^\\[Desktop Entry\\]/a X-Giao-Dien-Mac=true" "$GIAM_SAT_SNAP" > "$GIAM_SAT_MOI"
}
# Tệp Mission Center mà dock nên ghim: bản mới nếu nó là của bộ này và có dấu nhận diện, không thì bản của snap
giam_sat_ghim(){
  if grep -qs '^X-Giao-Dien-Mac=true' "$GIAM_SAT_MOI" && grep -qs '^Exec=env BAMF_DESKTOP_FILE_HINT=' "$GIAM_SAT_MOI"; then
    echo "$GIAM_SAT_MOI"; else echo "$GIAM_SAT_SNAP"; fi
}

panel_dang_chay(){
  gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
    --method org.freedesktop.DBus.NameHasOwner org.xfce.Panel 2>/dev/null | grep -q true
}

cau_hinh_thanh_tren(){
  local P=xfce4-panel i k ids=() a=()
  # Thanh đang chạy thì cho nghỉ trước khi đặt lại; cuối install.sh sẽ mở lại
  if panel_dang_chay; then
    xfce4-panel -q >/dev/null 2>&1 || true
    for i in 1 2 3 4 5 6 7 8 9 10; do panel_dang_chay || break; sleep 0.3; done
  fi
  xfconf-query -c $P -p / -rR 2>/dev/null || true
  q $P /configver int 2
  q $P /panels/dark-mode bool false   # luôn tắt: chế độ tối của thanh làm cả menu thả xuống thành nền tối
  q $P /panels/panel-1/position string "p=6;x=0;y=0"
  q $P /panels/panel-1/position-locked bool true
  q $P /panels/panel-1/length uint 100
  q $P /panels/panel-1/size uint 30
  q $P /panels/panel-1/icon-size uint 18
  # quả táo
  q $P /plugins/plugin-25 string applicationsmenu
  q $P /plugins/plugin-25/custom-menu bool true
  q $P /plugins/plugin-25/custom-menu-file string "$HOME/.config/xfce4/menu/apple.menu"
  q $P /plugins/plugin-25/show-button-title bool false
  q $P /plugins/plugin-25/show-menu-icons bool false
  q $P /plugins/plugin-25/show-tooltips bool false
  q $P /plugins/plugin-25/button-icon string start-here-symbolic
  ids+=(25 24)
  # menu File, Edit...
  if [ -n "$(find /usr/lib -name libappmenu-xfce.so -print -quit 2>/dev/null)" ]; then
    q $P /plugins/plugin-26 string appmenu
    q $P /plugins/plugin-26/compact-mode bool false
    q $P /plugins/plugin-26/bold-application-name bool true
    q $P /plugins/plugin-26/expand bool false
    ids+=(26)
  fi
  q $P /plugins/plugin-3 string separator
  q $P /plugins/plugin-3/expand bool true
  q $P /plugins/plugin-3/style uint 0
  ids+=(3)
  # thông số máy (24 = tên ứng dụng đang dùng)
  i=20
  for k in cpu ram gpu net app; do
    q $P /plugins/plugin-$i string genmon
    q $P /plugins/plugin-$i/command string "$B/chi-so.py $k"
    q $P /plugins/plugin-$i/use-label bool false
    q $P /plugins/plugin-$i/text string ""
    q $P /plugins/plugin-$i/update-period int "$([ $k = app ] && echo 5000 || echo 3000)"
    q $P /plugins/plugin-$i/enable-single-row bool true
    q $P /plugins/plugin-$i/font string "$([ $k = app ] && echo "Inter 10" || echo "Inter Medium 9")"
    if [ $k != app ] && { [ $k != gpu ] || command -v nvidia-smi >/dev/null; }; then ids+=($i); fi
    i=$((i+1))
  done
  # nút lớn VI / EN, để chạm khi dùng bàn phím ảo (iPad) không bấm được Ctrl+Shift
  if bo_go_co_san && { [ "$BO_GO" = 1 ] || [ -e "$HOME/.config/autostart/go-viet-anh.desktop" ]; }; then
    q $P /plugins/plugin-27 string genmon
    q $P /plugins/plugin-27/command string "$B/chi-so.py go"
    q $P /plugins/plugin-27/use-label bool false
    q $P /plugins/plugin-27/text string ""
    q $P /plugins/plugin-27/update-period int 2000
    q $P /plugins/plugin-27/enable-single-row bool true
    q $P /plugins/plugin-27/font string "Inter Medium 9"
    ids+=(27)
  fi
  q $P /plugins/plugin-6 string systray
  q $P /plugins/plugin-6/square-icons bool true
  q $P /plugins/plugin-7 string separator
  q $P /plugins/plugin-7/style uint 0
  # kính lúp
  q $P /plugins/plugin-1 string whiskermenu
  q $P /plugins/plugin-1/button-icon string system-search-symbolic
  q $P /plugins/plugin-1/show-button-icon bool true
  q $P /plugins/plugin-1/show-button-title bool false
  q $P /plugins/plugin-1/menu-width int 560
  q $P /plugins/plugin-1/menu-height int 600
  q $P /plugins/plugin-1/menu-opacity int 96
  q $P /plugins/plugin-1/position-search-alternate bool false
  q $P /plugins/plugin-1/position-categories-alternate bool true
  q $P /plugins/plugin-1/view-mode int 1
  q $P /plugins/plugin-1/launcher-icon-size int 3
  q $P /plugins/plugin-1/launcher-show-description bool false
  q $P /plugins/plugin-8 string clock
  q $P /plugins/plugin-8/mode uint 2
  q $P /plugins/plugin-8/digital-layout uint 3
  q $P /plugins/plugin-8/digital-time-format string "%a %d %b  %H:%M"
  q $P /plugins/plugin-8/digital-time-font string "Inter Medium 10"
  ids+=(6 7 1 8)
  for i in "${ids[@]}"; do a+=(-t int -s "$i"); done
  xfconf-query -c $P -p /panels/panel-1/plugin-ids -n -a "${a[@]}"
  xfconf-query -c $P -p /panels -n -a -t int -s 1
}

cau_hinh_phim_tat(){
  local C=xfce4-keyboard-shortcuts H="$B/phim-windows.py" g p v i k
  # Máy mới chưa có mục "custom": chép bộ mặc định sang rồi mới sửa
  for g in commands xfwm4; do
    if [ "$(xfconf-query -c $C -p /$g/custom/override 2>/dev/null)" != true ]; then
      xfconf-query -c $C -lv 2>/dev/null | grep "^/$g/default/" | while read -r p v; do
        p="/$g/custom/${p#/"$g"/default/}"
        xfconf-query -c $C -p "$p" >/dev/null 2>&1 && continue
        case "$p" in */startup-notify) q $C "$p" bool "$v";; *) q $C "$p" string "$v";; esac
      done
      q $C /$g/custom/override bool true
    fi
  done
  c(){ q $C "/commands/custom/$1" string "$2"; }
  w(){ q $C "/xfwm4/custom/$1" string "$2"; }
  # Gỡ phím XFCE chặn phím của ứng dụng (Ctrl+F4, Ctrl+F5, Alt+F12...) hoặc được chuyển chỗ
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do r $C "/xfwm4/custom/<Primary>F$i"; done
  for k in F6 F7 F8 F9 F10 F11 F12 Insert Delete; do r $C "/xfwm4/custom/<Alt>$k"; done
  for k in d Left Right Up Down; do r $C "/xfwm4/custom/<Primary><Alt>$k"; done
  for k in KP_Left KP_Right Tab; do r $C "/xfwm4/custom/<Super>$k"; done
  for k in "<Alt>F1" "<Alt>F3/startup-notify" "<Alt>F3" Super_L; do r $C "/commands/custom/$k"; done
  # Cửa sổ
  w "<Super>d" show_desktop_key
  w "<Super>Left" tile_left_key;            w "<Super>Right" tile_right_key
  w "<Super>Up" maximize_window_key
  w "<Primary><Super>Left" left_workspace_key; w "<Primary><Super>Right" right_workspace_key
  w "<Primary><Super>d" add_workspace_key;     w "<Primary><Super>F4" del_active_workspace_key
  w "<Shift><Super>Left" move_window_to_monitor_left_key; w "<Shift><Super>Right" move_window_to_monitor_right_key
  c "<Super>Down" "$H down"; c "<Super>m" "$H minimize"; c "<Shift><Super>m" "$H restore"
  for i in 1 2 3 4 5 6 7 8 9; do c "<Super>$i" "$H app $i"; done
  c "<Super>Tab" "xfdesktop --windowlist"
  # Menu, ứng dụng
  c "<Primary>Escape" "xfce4-popup-whiskermenu --center"
  c "<Super>s" xfce4-appfinder; c "<Super>q" xfce4-appfinder; c "<Super>r" "xfce4-appfinder -c"
  c "<Super>e" thunar; c "<Super>i" xfce4-settings-manager; c "<Super>x" "xfdesktop --menu"
  c "<Super>u" xfce4-accessibility-settings; c "<Super>p" "xfce4-display-settings --minimal"
  c "<Super>v" "$H clipboard"; c "<Super>period" gnome-characters
  c "<Primary><Shift>Escape" "$H monitor"
  # Chụp màn hình
  c Print xfce4-screenshooter
  c "<Shift>Print" "xfce4-screenshooter -r"
  c "<Shift><Super>s" "xfce4-screenshooter -r -c"
  c "<Alt>Print" "xfce4-screenshooter -w -c"
  c "<Super>Print" "sh -c 'mkdir -p ~/Pictures/Screenshots && xfce4-screenshooter -f -s ~/Pictures/Screenshots'"
}

# them_dock TEN DUONG_DAN...  -> ghim file .desktop đầu tiên có trên máy
them_dock(){
  local n="$1" f; shift
  for f in "$@"; do
    if [ -e "$f" ]; then
      printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$f" > "$DOCK/$n.dockitem"
      ITEMS+="${ITEMS:+, }'$n.dockitem'"; return
    fi
  done
}

cau_hinh_dock(){
  local A=/usr/share/applications U="$HOME/.local/share/applications" N=/var/lib/snapd/desktop/applications
  local S=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/ ITEMS="" cu
  DOCK="$HOME/.config/plank/dock1/launchers"; mkdir -p "$DOCK"
  # Dock đang chạy sẽ ghi đè thứ tự icon bằng thứ tự nó đang giữ, nên cho nghỉ trước;
  # cuối install.sh mở lại. Tắt trợ lý trước để nó không tự mở lại dock giữa chừng.
  if [ "${XDG_CURRENT_DESKTOP:-}" = XFCE ] && [ -n "${DISPLAY:-}" ]; then
    pkill -u "$USER" -f "^/usr/bin/python3 -I $B/plank-tu-chinh.py$" || true
    pkill -u "$USER" -x plank || true
    for cu in 1 2 3 4 5 6 7 8 9 10; do pgrep -u "$USER" -x plank >/dev/null || break; sleep 0.3; done
  fi
  gsettings set $S theme MacOS-Glass
  gsettings set $S icon-size 52
  gsettings set $S zoom-enabled true
  gsettings set $S zoom-percent 150
  gsettings set $S hide-mode none
  gsettings set $S position bottom
  cu=$(gsettings get $S dock-items)
  # Mission Center đã ghim theo bản của snap (bản cài trước): chuyển sang bản mới, giữ nguyên vị trí trên dock
  local ghim f; ghim=$(giam_sat_ghim)
  if [ "$ghim" != "$GIAM_SAT_SNAP" ]; then
    for f in "$DOCK"/*.dockitem; do
      if grep -qsxF "Launcher=file://$GIAM_SAT_SNAP" "$f"; then
        printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$ghim" > "$f"
      fi
    done
  fi
  if [ "${DAT_LAI_DOCK:-0}" = 0 ] && [ -e "$STATE/dock-da-dat" ] && [ -e "$DOCK/trash.dockitem" ]; then
    # Cài lại: giữ các ứng dụng người dùng đã ghim, chỉ đưa thùng rác về cuối như macOS
    case "$cu" in
      *"'trash.dockitem']"|"@as []") ;;
      *"'trash.dockitem'"*) gsettings set $S dock-items "$(printf %s "$cu" | sed "s/'trash.dockitem', //; s/]\$/, 'trash.dockitem']/")";;
    esac
    return
  fi
  # Plank tự ghim lại mọi mục còn sót, nên dọn mục cũ (bản gốc đã nằm trong bản sao lưu)
  rm -f "${DOCK:?}"/*.dockitem
  them_dock thunar $A/thunar.desktop
  them_dock launchpad "$U/launchpad.desktop"
  them_dock trinh-duyet $A/google-chrome.desktop $A/firefox.desktop $N/firefox_firefox.desktop $A/chromium.desktop $N/chromium_chromium.desktop $A/microsoft-edge.desktop $A/brave-browser.desktop
  them_dock vscode $A/com.microsoft.VSCode.desktop $A/code.desktop $N/code_code.desktop
  # Claude: ghim bản hệ thống, vì dock nhận cửa sổ đang chạy theo bản đó (ghim bản khác sẽ ra hai icon)
  them_dock claude $A/com.anthropic.Claude.desktop "$U/com.anthropic.Claude.desktop" $A/claude-desktop.desktop
  them_dock terminal $A/xfce4-terminal.desktop
  them_dock giam-sat "$ghim" $A/org.gnome.SystemMonitor.desktop $A/xfce4-taskmanager.desktop
  them_dock settings $A/xfce-settings-manager.desktop
  printf '[PlankDockItemPreferences]\nLauncher=docklet://trash\n' > "$DOCK/trash.dockitem"; ITEMS+=", 'trash.dockitem'"
  gsettings set $S dock-items "[$ITEMS]"
  : > "$STATE/dock-da-dat"
}
