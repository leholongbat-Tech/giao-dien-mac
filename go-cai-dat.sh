#!/bin/bash
# Gỡ giao diện Mac và trả cấu hình về như trước lần cài đầu tiên. Không gỡ các gói apt/snap.
set -euo pipefail
DATA="$HOME/.local/share" CONF="$HOME/.config" BIN="$HOME/.local/bin" STATE="$HOME/.local/state/giao-dien-mac"
USER="${USER:-$(id -un)}"
. "$(dirname "$(readlink -f "$0")")/lib/bo-go.sh"
[ -d "$STATE/goc" ] || { echo "Không thấy bản sao lưu gốc ở $STATE/goc nên không gỡ tự động." >&2; exit 1; }
echo "Sẽ gỡ giao diện Mac và trả cấu hình XFCE, GTK, Plank, bộ gõ, tự chạy về bản sao lưu gốc:"
echo "  $STATE/goc"
echo "Các thay đổi bạn tự làm sau khi cài cũng bị thay; bản hiện tại được cất ở $STATE/truoc-khi-go-*"
if [ "${1:-}" != --dong-y ]; then read -rp "Tiếp tục? [c/K] " x; [ "$x" = c ] || [ "$x" = C ] || exit 0; fi

pkill -u "$USER" -f "^/usr/bin/python3 -I $BIN/(plank-tu-chinh|phim-win-menu|ten-ung-dung|go-viet-anh).py$" || true
if [ -x "$BIN/mac-ui-hieu-ung.sh" ]; then "$BIN/mac-ui-hieu-ung.sh" tat || true; fi   # tắt picom, trả hiệu ứng về xfwm4
rm -f "${STATE:?}/picom-bat" "${STATE:?}/picom-da-hoi" "${STATE:?}/chuyen-dong-da-dat"
cat_giu="$STATE/truoc-khi-go-$(date +%Y%m%d-%H%M%S)"; mkdir -p "$cat_giu"
# xfconfd giữ cài đặt trong bộ nhớ và ghi ra đĩa lúc thoát. Cho nó thoát TRƯỚC khi trả cấu hình,
# nếu không nó ghi đè cài đặt Mac lên bản vừa trả về (xảy ra khi vừa có cài đặt đổi trong vài giây trước đó).
dung_xfconfd(){
  local i
  pkill -u "$USER" -x xfconfd || true
  for i in $(seq 1 30); do pgrep -u "$USER" -x xfconfd >/dev/null || return 0; sleep 0.1; done
}
dung_xfconfd
for d in xfce4 gtk-3.0 gtk-4.0 plank; do
  if [ -e "$CONF/$d" ]; then mv "$CONF/$d" "$cat_giu/"; fi
  if [ -e "$STATE/goc/$d" ]; then cp -a "$STATE/goc/$d" "$CONF/"; fi
done
# Tự chạy khi đăng nhập: chỉ đụng tới các mục của bộ này, các mục khác của bạn giữ nguyên
mkdir -p "$cat_giu/autostart"
for f in plank phim-win-menu ten-ung-dung mac-ui-khoi-dong go-viet-anh; do
  if [ -e "$CONF/autostart/$f.desktop" ]; then mv "$CONF/autostart/$f.desktop" "$cat_giu/autostart/"; fi
  if [ -e "$STATE/goc/autostart/$f.desktop" ]; then cp -a "$STATE/goc/autostart/$f.desktop" "$CONF/autostart/"; fi
done
bo_go_tra_lai "$cat_giu"
dung_xfconfd   # nếu có chương trình vừa gọi nó dậy giữa chừng: cho thoát để lần sau đọc cấu hình vừa trả về
S=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
if [ -s "$STATE/goc/plank.txt" ]; then
  while read -r _ k v; do gsettings set "$S" "$k" "$v" 2>/dev/null || true; done < "$STATE/goc/plank.txt"
fi
# Script và mục menu: cất vào cùng chỗ thay vì xóa hẳn
mkdir -p "$cat_giu/bin" "$cat_giu/applications"
for f in chi-so.py launchpad.py phim-win-menu.py phim-windows.py plank-tu-chinh.py ten-ung-dung.py ve-may-nay.py hien-lai-dock.sh mac-ui-khoi-dong.sh mac-ui-hieu-ung.sh xfwm4 go-viet-anh.py; do
  if [ -e "$BIN/$f" ]; then mv "$BIN/$f" "$cat_giu/bin/"; fi
done
if [ -e "$CONF/picom/giao-dien-mac.conf" ]; then mv "$CONF/picom/giao-dien-mac.conf" "$cat_giu/"; fi
if grep -qs "^X-Giao-Dien-Mac=true" "$CONF/autostart/picom.desktop"; then mv "$CONF/autostart/picom.desktop" "$cat_giu/autostart/"; fi
mkdir -p "$cat_giu/themes"
for f in Mac-Thanh-Toi Mac-Thanh-Sang; do
  if [ -e "$HOME/.themes/$f" ]; then mv "$HOME/.themes/$f" "$cat_giu/themes/"; fi
done
for f in launchpad hien-lai-dock; do
  if [ -e "$DATA/applications/$f.desktop" ]; then mv "$DATA/applications/$f.desktop" "$cat_giu/applications/"; fi
done
# Bản mở Mission Center do bộ này tạo (có dấu riêng); bản bạn tự tạo thì giữ nguyên
f="$DATA/applications/mission-center_mission-center.desktop"
if grep -qs "^X-Giao-Dien-Mac=true" "$f"; then mv "$f" "$cat_giu/applications/"; fi
if [ -e "$STATE/phien-cu" ]; then
  sudo busctl call org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" org.freedesktop.Accounts.User SetXSession s "$(cat "$STATE/phien-cu")" || true
fi
echo "Đã gỡ. Hãy khởi động lại máy. Theme, icon và hình nền WhiteSur vẫn còn trên đĩa nhưng không dùng nữa."
