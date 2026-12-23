#!/bin/bash
# Cài giao diện kiểu macOS (XFCE) cho Ubuntu/Debian. Chạy: ./install.sh   Xem tùy chọn: ./install.sh --help
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

usage(){ cat <<'U'
Dùng: ./install.sh [tùy chọn]
  --khong-goi        Không cài gói hệ thống (không cần sudo); dùng khi các gói đã có sẵn
  --khong-phim-tat   Giữ nguyên phím tắt hiện tại
  --khong-hinh-nen   Không tải bộ hình nền 4K
  --khong-doi-phien  Không đặt XFCE làm giao diện mặc định khi đăng nhập
  --dat-lai-dock     Xếp lại dock như mặc định (bình thường, cài lại sẽ giữ các ứng dụng bạn đã ghim)
  --khong-bo-goc     Không dùng picom để bo tròn bốn góc cửa sổ (giữ hiệu ứng của xfwm4)
  --khong-bo-go      Không cài và không chỉnh bộ gõ tiếng Việt
  -h, --help         Hiện hướng dẫn này
U
}
GOI=1 PHIM=1 NEN=1 PHIEN=1 DAT_LAI_DOCK=0 BO_GOC=1 BO_GO=1
for a in "$@"; do case "$a" in
  --khong-goi) GOI=0;; --khong-phim-tat) PHIM=0;; --khong-hinh-nen) NEN=0;; --khong-doi-phien) PHIEN=0;; --dat-lai-dock) DAT_LAI_DOCK=1;; --khong-bo-goc) BO_GOC=0;; --khong-bo-go) BO_GO=0;;
  -h|--help) usage; exit 0;;
  *) echo "Không hiểu tùy chọn: $a" >&2; usage >&2; exit 2;;
esac; done

buoc(){ printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
canh_bao(){ printf '\033[1;33mLưu ý:\033[0m %s\n' "$*" >&2; }
loi(){ printf '\033[1;31mLỗi:\033[0m %s\n' "$*" >&2; exit 1; }
trap 'loi "dừng ở dòng $LINENO. Chưa cài xong; sửa lỗi ở trên rồi chạy lại ./install.sh là được."' ERR

[ "$(id -u)" -ne 0 ] || loi "đừng chạy bằng sudo. Hãy chạy bằng tài khoản của bạn; script sẽ tự hỏi mật khẩu khi cần."
[ "$(uname -s)" = Linux ] || loi "bộ này chỉ dùng cho Linux."
export USER="${USER:-$(id -un)}"
# xfconf và gsettings cần D-Bus; khi cài qua SSH mà không có thì tạo một phiên tạm
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
  command -v dbus-run-session >/dev/null || loi "thiếu dbus-run-session (gói dbus)."
  exec dbus-run-session -- "$PWD/install.sh" "$@"
fi

# Phiên bản cố định của các phần tải từ ngoài, để lần nào cài cũng ra giống nhau
GH=https://github.com/vinceliuice RAW=https://raw.githubusercontent.com/vinceliuice
THEME_REV=7ce45b4593cc5dc0073536e48761235c4acfe477
THEME_SHA=2635570e218afab2d34b0663287054f7b995b9f7f810e97410dcad389987d5ba
ICON_REV=73d8040da51a9ed74e47c7366e7e9ff437601a5c
CURSOR_REV=e190baf618ed95ee217d2fd45589bd309b37672b
WALL_REV=5c1d7ca20b8de0a7efe443792c19e49277262e02

DATA="$HOME/.local/share" CONF="$HOME/.config" BIN="$HOME/.local/bin"
STATE="$HOME/.local/state/giao-dien-mac" CACHE="$HOME/.cache/giao-dien-mac"
# shellcheck source=lib/bo-go.sh
. lib/bo-go.sh

if [ $GOI = 1 ]; then
  buoc "Cài các gói cần thiết (cần mật khẩu sudo)"
  command -v apt-get >/dev/null || loi "bộ này cần Ubuntu hoặc Debian (apt)."
  sudo apt-get update -qq || canh_bao "apt update có lỗi, vẫn thử cài tiếp."
  can=(xfce4 xfce4-terminal xfce4-appfinder xfce4-whiskermenu-plugin xfce4-genmon-plugin xfce4-screenshooter xfce4-notifyd
       thunar exo-utils plank python3-gi python3-pil gir1.2-gtk-3.0 gir1.2-wnck-3.0 libglib2.0-bin
       x11-utils x11-xserver-utils libxi6 procps git curl xz-utils)
  them=(picom fonts-inter xfce4-appmenu-plugin appmenu-gtk3-module appmenu-registrar mousepad gnome-characters xfce4-clipman-plugin xfce4-taskmanager)
  co=(); for p in "${them[@]}"; do
    if apt-cache show "$p" >/dev/null 2>&1; then co+=("$p"); else canh_bao "kho phần mềm không có $p, bỏ qua."; fi
  done
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${can[@]}" "${co[@]}"
  if command -v snap >/dev/null && ! snap list mission-center >/dev/null 2>&1; then
    sudo snap install mission-center || canh_bao "không cài được Mission Center, bỏ qua."
  fi
  if [ $BO_GO = 1 ]; then buoc "Cài bộ gõ tiếng Việt (ibus-bamboo)"; bo_go_cai_goi; fi
fi
for c in xfconf-query xfce4-panel plank gsettings gresource git curl xz python3; do
  command -v $c >/dev/null || loi "thiếu lệnh $c. Hãy chạy lại không kèm --khong-goi."
done

buoc "Sao lưu cấu hình hiện tại"
# Lần đầu: bản gốc, dùng khi gỡ. Chép xong mới đổi tên, để lần cài dở không để lại bản gốc thiếu.
luu="$STATE/sao-luu-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$luu"
for d in xfce4 gtk-3.0 gtk-4.0 plank autostart; do
  if [ -e "$CONF/$d" ]; then cp -a "$CONF/$d" "$luu/"; fi
done
gsettings list-recursively net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/ > "$luu/plank.txt" 2>/dev/null || true
if [ ! -e "$STATE/goc" ]; then mv "$luu" "$STATE/goc"; luu="$STATE/goc"; fi
echo "$luu"
mkdir -p "$DATA"/{icons/hicolor/scalable/apps,applications,backgrounds/macOS,plank/themes/MacOS-Glass,mac-ui/apps} \
  "$HOME/.themes" "$CONF"/{autostart,gtk-3.0,gtk-4.0,xfce4/menu} "$BIN" "$CACHE"

buoc "Tải theme, icon, con trỏ"
# lay_repo TEN REV -> tải đúng một phiên bản vào $CACHE/TEN
lay_repo(){
  local d="$CACHE/$1"
  if [ "$(git -C "$d" rev-parse HEAD 2>/dev/null || true)" != "$2" ]; then
    mkdir -p "$d"; git -C "$d" init -q
    git -C "$d" fetch -q --depth 1 "$GH/$1" "$2"
    git -C "$d" checkout -q -f FETCH_HEAD
  fi
}
kiem(){ echo "$2  $1" | sha256sum -c --status >/dev/null 2>&1; }
t="$CACHE/WhiteSur-Light.tar.xz"
kiem "$t" $THEME_SHA || curl -fsSL --retry 3 -o "$t" "$RAW/WhiteSur-gtk-theme/$THEME_REV/release/WhiteSur-Light.tar.xz"
kiem "$t" $THEME_SHA || loi "tệp theme tải về không đúng mã kiểm tra."
tar xJf "$t" -C "$HOME/.themes" --no-same-owner
lay_repo WhiteSur-icon-theme $ICON_REV
bash "$CACHE/WhiteSur-icon-theme/install.sh" -d "$DATA/icons" >/dev/null
lay_repo WhiteSur-cursors $CURSOR_REV
mkdir -p "$DATA/icons/WhiteSur-cursors"; cp -r "$CACHE/WhiteSur-cursors/dist/." "$DATA/icons/WhiteSur-cursors/"

cp files/backgrounds/*.jpg "$DATA/backgrounds/macOS/"
if [ $NEN = 1 ]; then
  buoc "Tải bộ hình nền 4K"
  while read -r sha ten; do
    f="$DATA/backgrounds/macOS/$ten"
    kiem "$f" "$sha" && continue
    # tải vào bộ nhớ đệm trước, để hình hỏng không lọt vào thư mục hình nền
    if curl -fsSL --retry 3 -o "$CACHE/$ten" "$RAW/WhiteSur-wallpapers/$WALL_REV/4k/$ten" && kiem "$CACHE/$ten" "$sha"; then
      mv "$CACHE/$ten" "$f"; echo "  $ten"
    else canh_bao "không tải được $ten, bỏ qua."; fi
  done < lib/hinh-nen.sha256
fi

buoc "Chép script, icon, dock, menu"
for f in files/bin/*; do if [ -f "$f" ]; then install -m 755 "$f" "$BIN/"; fi; done   # bỏ qua thư mục lạ như __pycache__
cp files/icons/*.svg "$DATA/icons/hicolor/scalable/apps/"
cp files/plank/dock.theme "$DATA/plank/themes/MacOS-Glass/"
# Hai bộ màu của thanh trên (chữ sáng / chữ tối), GTK tìm trong ~/.themes
cp -r files/themes/. "$HOME/.themes/"
# picom: bo tròn bốn góc cửa sổ. Gói picom tự chạy lúc đăng nhập với cấu hình mặc định, nên tắt mục đó đi
# (mac-ui-hieu-ung.sh mới là nơi bật picom, với cấu hình của bộ này).
mkdir -p "$CONF/picom"; cp files/picom/picom.conf "$CONF/picom/giao-dien-mac.conf"
if [ ! -e "$CONF/autostart/picom.desktop" ]; then
  printf '[Desktop Entry]\nType=Application\nName=picom\nHidden=true\nX-Giao-Dien-Mac=true\n' > "$CONF/autostart/picom.desktop"
fi
# Lần cài đầu thì bật; các lần sau giữ lựa chọn của người dùng (mac-ui-hieu-ung.sh tat / bat)
if [ ! -e "$STATE/picom-da-hoi" ]; then
  if [ $BO_GOC = 1 ]; then touch "$STATE/picom-bat"; fi
  touch "$STATE/picom-da-hoi"
elif [ $BO_GOC = 0 ]; then
  rm -f "${STATE:?}/picom-bat"
fi
# Quả táo màu trắng cho lúc thanh trên nằm trên nền tối: tô lại từ icon của theme
tao="$DATA/icons/WhiteSur-light/status/24/start-here-symbolic.svg"
if [ -e "$tao" ]; then
  sed -E 's/#[0-9a-fA-F]{6}\b/#f5f5f5/g; s/#[0-9a-fA-F]{3}\b/#f5f5f5/g' "$tao" > "$DATA/icons/hicolor/scalable/apps/mac-menu-trang.svg"
fi
gtk-update-icon-cache -q -t -f "$DATA/icons/hicolor" 2>/dev/null || true
# muc TEP TEN LENH ICON [dòng thêm]
muc(){ printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nIcon=%s\nTerminal=false\n%b' "$2" "$3" "$4" "${5:-}" > "$1"; }
A="$DATA/mac-ui/apps"
muc "$A/mac-about.desktop"    "Giới thiệu về máy này" "$BIN/ve-may-nay.py" computer
muc "$A/mac-settings.desktop" "Cài đặt hệ thống…" xfce4-settings-manager preferences-system
muc "$A/mac-monitor.desktop"  "Giám sát hoạt động" "$BIN/phim-windows.py monitor" utilities-system-monitor
muc "$A/mac-dock.desktop"     "Hiện lại dock" "$BIN/hien-lai-dock.sh" mac-launchpad
muc "$A/mac-kill.desktop"     "Buộc thoát…" xkill process-stop
muc "$A/mac-logout.desktop"   "Đăng xuất / Khởi động lại…" xfce4-session-logout system-log-out
muc "$DATA/applications/launchpad.desktop" Launchpad "$BIN/launchpad.py" mac-launchpad 'NoDisplay=true\nStartupNotify=false\n'
muc "$DATA/applications/hien-lai-dock.desktop" "Hiện lại dock" "$BIN/hien-lai-dock.sh" mac-launchpad 'Comment=Mở lại dock và thanh trên khi bị mất\nKeywords=dock;thanh;khoi phuc;plank;panel;\nCategories=Utility;\n'
cat > "$CONF/xfce4/menu/apple.menu" <<M
<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
<Menu><Name>Apple</Name><AppDir>$A</AppDir><Include><All/></Include>
<Layout><Filename>mac-about.desktop</Filename><Separator/><Filename>mac-settings.desktop</Filename><Filename>mac-monitor.desktop</Filename><Separator/><Filename>mac-dock.desktop</Filename><Filename>mac-kill.desktop</Filename><Separator/><Filename>mac-logout.desktop</Filename></Layout></Menu>
M
tu_chay='OnlyShowIn=XFCE;\nX-GNOME-Autostart-enabled=true\n'
muc "$CONF/autostart/plank.desktop" Plank "$BIN/plank-tu-chinh.py" plank "$tu_chay"
muc "$CONF/autostart/phim-win-menu.desktop" "Phím Win mở menu" "$BIN/phim-win-menu.py" input-keyboard "$tu_chay"
muc "$CONF/autostart/ten-ung-dung.desktop" "Tên ứng dụng trên thanh trên" "$BIN/ten-ung-dung.py" preferences-desktop "$tu_chay"
muc "$CONF/autostart/mac-ui-khoi-dong.desktop" "Giao diện Mac: hình nền và menu" "$BIN/mac-ui-khoi-dong.sh" preferences-desktop "$tu_chay"

# CSS: để trong file riêng rồi @import, không đụng phần người dùng tự viết
cp files/mac-ui.css "$DATA/mac-ui/gtk-3.css"
G4="$HOME/.themes/WhiteSur-Light/gtk-4.0/gtk.gresource"
gresource list "$G4" | while read -r p; do
  f="$DATA/mac-ui/gtk-4.0/${p#/org/gnome/theme/}"; mkdir -p "$(dirname "$f")"; gresource extract "$G4" "$p" > "$f"
done
nap_css(){ # nap_css TEP_DICH TEP_NGUON
  local dong="@import url(\"file://$2\"); /* giao-dien-mac */"
  if [ -e "$1" ]; then
    if ! grep -qF '/* giao-dien-mac */' "$1"; then printf '%s\n' "$dong" | cat - "$1" > "$1.moi"; mv "$1.moi" "$1"; fi
  else printf '%s\n' "$dong" > "$1"; fi
}
nap_css "$CONF/gtk-3.0/gtk.css" "$DATA/mac-ui/gtk-3.css"
nap_css "$CONF/gtk-4.0/gtk.css" "$DATA/mac-ui/gtk-4.0/gtk.css"

buoc "Đặt cấu hình XFCE"
# shellcheck source=lib/cau-hinh.sh
. lib/cau-hinh.sh
cau_hinh_giao_dien
cau_hinh_thanh_tren
[ $PHIM = 0 ] || cau_hinh_phim_tat
cau_hinh_giam_sat
cau_hinh_dock
if [ $BO_GO = 1 ] && bo_go_co_san; then
  buoc "Chỉnh bộ gõ tiếng Việt cho giống UniKey"
  bo_go_cau_hinh
fi

if [ "${XDG_CURRENT_DESKTOP:-}" = XFCE ] && [ -n "${DISPLAY:-}" ]; then
  buoc "Nạp lại thanh trên và dock"
  # Chỉ nạp lại khi thanh đang chạy: nếu không, xfce4-panel -r mở hộp thoại hỏi và bộ cài đứng chờ mãi.
  # Thanh đã tắt thì hien-lai-dock.sh mở lại.
  if panel_dang_chay; then xfce4-panel -r >/dev/null 2>&1 || true; fi
  "$BIN/hien-lai-dock.sh"
  if [ -e "$STATE/picom-bat" ]; then "$BIN/mac-ui-hieu-ung.sh" bat
  elif pgrep -u "$USER" -f "^picom --config $CONF/picom/giao-dien-mac.conf$" >/dev/null; then "$BIN/mac-ui-hieu-ung.sh" tat; fi
elif [ $PHIEN = 1 ] && [ -e /usr/share/xsessions/xfce.desktop ]; then
  buoc "Đặt XFCE làm giao diện mặc định khi đăng nhập"
  U="/org/freedesktop/Accounts/User$(id -u)" IF=org.freedesktop.Accounts.User
  cu=$(busctl get-property org.freedesktop.Accounts "$U" $IF XSession 2>/dev/null | cut -d'"' -f2 || true)
  if sudo busctl call org.freedesktop.Accounts "$U" $IF SetXSession s xfce 2>/dev/null; then
    [ -e "$STATE/phien-cu" ] || echo "$cu" > "$STATE/phien-cu"
  else canh_bao "không tự đặt được. Ở màn hình đăng nhập, bấm bánh răng rồi chọn \"Xfce Session\"."; fi
fi

buoc "Xong!"
cat <<K
Hãy KHỞI ĐỘNG LẠI MÁY để giao diện lên đầy đủ (menu trên thanh trên chỉ bật từ lần đăng nhập sau).
Nếu vào máy mà chưa thấy giao diện Mac: ở màn hình đăng nhập, chọn phiên "Xfce Session".
Gỡ và trả lại như cũ: ./go-cai-dat.sh
K
