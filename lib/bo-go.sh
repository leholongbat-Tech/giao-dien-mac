# Bộ gõ tiếng Việt ibus-bamboo, chỉnh cho giống UniKey. install.sh và go-cai-dat.sh nạp file này; không chạy trực tiếp.
BG_GOC="$HOME/.local/state/giao-dien-mac/bo-go-goc"   # cấu hình bộ gõ trước lần cài đầu tiên
BG_CONF="$HOME/.config/ibus-bamboo"
BG_G=org.freedesktop.ibus.general

bo_go_co_san(){ [ -x /usr/lib/ibus-bamboo/ibus-engine-bamboo ] && command -v ibus >/dev/null; }

# ibus-bamboo không có trong kho Ubuntu: lấy từ PPA chính thức của tác giả (chỉ dùng được trên Ubuntu và các bản dựa trên nó)
bo_go_cai_goi(){
  if ! apt-cache show ibus-bamboo >/dev/null 2>&1; then
    local ban ppa=https://ppa.launchpadcontent.net/bamboo-engine/ibus-bamboo/ubuntu
    ban=$(. /etc/os-release; echo "${UBUNTU_CODENAME:-}")
    # Xem trước PPA có bản cho máy này không; thêm nhầm thì "apt update" sẽ báo lỗi mãi về sau
    if [ -z "$ban" ] || ! curl -fsL --retry 3 -o /dev/null "$ppa/dists/$ban/InRelease"; then
      canh_bao "không có ibus-bamboo cho bản hệ điều hành này, bỏ qua bộ gõ tiếng Việt."; return 0
    fi
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends software-properties-common
    sudo add-apt-repository -y ppa:bamboo-engine/ibus-bamboo >/dev/null || true
  fi
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ibus ibus-gtk3 ibus-gtk4 im-config ibus-bamboo || canh_bao "không cài được ibus-bamboo, bỏ qua bộ gõ tiếng Việt."
}

# them_bo_go KHÓA dau|cuoi: thêm Bamboo và bàn phím US vào danh sách của ibus, giữ các bộ gõ đang có
them_bo_go(){
  gsettings set $BG_G "$1" "$(gsettings get $BG_G "$1" | python3 -I -c '
import ast, sys
co = ast.literal_eval(sys.stdin.read().replace("@as", "").strip())
moi = [e for e in ("Bamboo", "xkb:us::eng") if e not in co]
print(moi + co if sys.argv[1] == "dau" else co + moi)' "$2")"
}

bo_go_cau_hinh(){
  muc "$HOME/.config/autostart/go-viet-anh.desktop" "Ctrl+Shift chuyển gõ Việt / Anh" "$HOME/.local/bin/go-viet-anh.py" input-keyboard "$tu_chay"
  # Chỉ đặt ở lần cài đầu; các lần sau giữ kiểu gõ bạn đã tự chọn
  if [ -e "$BG_GOC" ]; then return 0; fi
  local tam="$BG_GOC.dang-luu" k
  rm -rf "${tam:?}"; mkdir -p "$tam"
  if [ -e "$BG_CONF" ]; then cp -a "$BG_CONF" "$tam/ibus-bamboo"; fi
  if [ -e "$HOME/.xinputrc" ]; then mv "$HOME/.xinputrc" "$tam/xinputrc"; fi   # chuyển đi: im-config không ghi đè tệp bạn tự viết
  for k in preload-engines engines-order; do dconf read "/desktop/ibus/general/$k" > "$tam/$k"; done
  mv "$tam" "$BG_GOC"

  im-config -n ibus >/dev/null 2>&1 || canh_bao "im-config lỗi; nếu đăng nhập lại mà chưa gõ được tiếng Việt, chạy: im-config -n ibus"
  them_bo_go engines-order dau      # bộ gõ đứng đầu là bộ gõ được bật lúc đăng nhập
  them_bo_go preload-engines cuoi
  mkdir -p "$BG_CONF"
  python3 -I - "$BG_CONF/ibus-bamboo.config.json" <<'P'
import json, sys
try:
    c = json.load(open(sys.argv[1], encoding="utf-8"))
except (OSError, ValueError):
    c = {}
# "Telex 2" của Bamboo mới là Telex của UniKey (w -> ư, [ -> ơ, ] -> ư). Đang dùng VNI hay kiểu khác thì giữ nguyên.
if c.get("InputMethod", "Telex") == "Telex":
    c["InputMethod"] = "Telex 2"
# Phím mở bảng chế độ gõ: mặc định là Shift+~ nên không gõ được dấu ~; chuyển sang Ctrl+Shift+~
phim = c.get("Shortcuts") or [1, 126, 0, 0, 0, 0, 0, 0, 5, 117]
if phim[:2] == [1, 126]:
    phim[:2] = [5, 126]
c["Shortcuts"] = phim
json.dump(c, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
P
  # Đang gõ bằng Bamboo thì bật lại để nó đọc cấu hình mới
  if [ "$(ibus engine 2>/dev/null || true)" = Bamboo ]; then ibus engine xkb:us::eng; ibus engine Bamboo; fi
}

# bo_go_tra_lai THƯ_MỤC_CẤT: đưa cấu hình bộ gõ về như trước khi cài
bo_go_tra_lai(){
  local k v
  [ -e "$BG_GOC" ] || return 0
  if [ -e "$BG_CONF" ]; then mv "$BG_CONF" "$1/ibus-bamboo"; fi
  if [ -e "$BG_GOC/ibus-bamboo" ]; then cp -a "$BG_GOC/ibus-bamboo" "$BG_CONF"; fi
  if [ -e "$HOME/.xinputrc" ]; then mv "$HOME/.xinputrc" "$1/xinputrc"; fi
  if [ -e "$BG_GOC/xinputrc" ]; then cp -a "$BG_GOC/xinputrc" "$HOME/.xinputrc"; fi
  for k in preload-engines engines-order; do
    v=$(cat "$BG_GOC/$k")
    if [ -n "$v" ]; then gsettings set $BG_G $k "$v" || true; else gsettings reset $BG_G $k || true; fi
  done
  mv "$BG_GOC" "$1/bo-go-goc"   # để lần cài sau lại chỉnh từ đầu
}
