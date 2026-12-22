#!/bin/bash
# Bo tròn cả bốn góc cửa sổ bằng picom (thay phần hiệu ứng của xfwm4).
#   mac-ui-hieu-ung.sh bat   bật (cũng chạy lúc đăng nhập nếu đang bật)
#   mac-ui-hieu-ung.sh tat   tắt, quay về hiệu ứng của xfwm4
# Nếu picom không chạy được hoặc sập liên tục, tự quay về hiệu ứng của xfwm4 để thanh trên và dock không bị nền đen.
CONF="$HOME/.config/picom/giao-dien-mac.conf"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/giao-dien-mac"
MH="${DISPLAY%.[0-9]}"   # ":0" và ":0.0" là cùng một màn hình
STOP="${XDG_RUNTIME_DIR:-/tmp}/mac-ui-picom-tat${MH//[^0-9]/-}"
HONG="${XDG_RUNTIME_DIR:-/tmp}/mac-ui-picom-hong${MH//[^0-9]/-}"   # picom đã sập trong phiên này (tệp xfwm4 cũng xem)
xfwm(){ xfconf-query -c xfwm4 -p /general/use_compositing -n -t bool -s "$1"; }
cung_man_hinh(){ grep -qzE "^DISPLAY=$MH(\.[0-9]+)?$" "/proc/$1/environ" 2>/dev/null; }
dang_chay(){ pgrep -u "$USER" -f "^picom --config $CONF$" >/dev/null; }

# xfwm4 của đúng màn hình này đang ở chế độ nào: off (nhường picom), on (tự làm hiệu ứng), hoặc rỗng nếu không chạy
che_do(){
  local p
  for p in $(pgrep -u "$USER" -x xfwm4); do
    cung_man_hinh "$p" || continue
    if tr '\0' ' ' <"/proc/$p/cmdline" | grep -q -- "--compositor=off"; then echo off; else echo on; fi
    return
  done
}
# Hai chế độ này chỉ chọn được lúc mở, nên khi cần đổi thì thay xfwm4 đang chạy; các cửa sổ giữ nguyên.
# doi_xfwm4 off|on: tệp ~/.local/bin/xfwm4 tự chọn chế độ theo picom-bat và HONG, ở đây chỉ mở lại và chờ.
doi_xfwm4(){
  local p i m=()
  [ -x "$HOME/.local/bin/xfwm4" ] || return 0
  exec 9>"${XDG_RUNTIME_DIR:-/tmp}/mac-ui-xfwm4.lock"; flock -w 10 9
  case "$(che_do)" in "$1"|"") exec 9>&-; return 0;; esac
  # mượn môi trường của phiên desktop, để phiên XFCE nhận xfwm4 mới và tự mở lại nếu nó sập
  for p in $(pgrep -u "$USER" -x "xfsettingsd|xfce4-panel"); do
    cung_man_hinh "$p" || continue
    mapfile -d '' -t m <"/proc/$p/environ"
    if printf '%s\n' "${m[@]}" | grep -q "^SESSION_MANAGER="; then break; fi
  done
  env "${m[@]}" setsid -f systemd-cat -t xfwm4 "$HOME/.local/bin/xfwm4" --replace </dev/null 9>&-   # log vào journal
  for i in $(seq 1 25); do sleep 0.2; [ "$(che_do)" = "$1" ] && break; done
  exec 9>&-
}

case "${1:-bat}" in
tat)
  rm -f "${STATE:?}/picom-bat"; touch "$STOP"
  pkill -u "$USER" -f "^picom --config $CONF$"; sleep 0.5
  xfwm true; doi_xfwm4 on;;
bat)
  if ! command -v picom >/dev/null || [ ! -e "$CONF" ]; then
    if [ -e "$STATE/picom-bat" ]; then rm -f "${STATE:?}/picom-bat"; xfwm true; doi_xfwm4 on; fi   # picom đã bị gỡ
    exit 0
  fi
  mkdir -p "$STATE"; touch "$STATE/picom-bat"
  if dang_chay; then doi_xfwm4 off; exit 0; fi
  systemd-run --user --collect --quiet -p KillMode=process -E DISPLAY="$DISPLAY" ${XAUTHORITY:+-E XAUTHORITY="$XAUTHORITY"} "$0" giam-sat 2>/dev/null \
    || setsid -f "$0" giam-sat >/dev/null 2>&1 </dev/null;;
giam-sat)
  rm -f "${STOP:?}" "${HONG:?}"; xfwm false; sleep 1
  # picom chạy ổn rồi mới đổi xfwm4 (đăng nhập bình thường thì xfwm4 đã đúng chế độ, không phải đổi)
  ( for i in 1 2 3 4 5; do sleep 3; [ -e "$STOP" ] && break; if dang_chay; then doi_xfwm4 off; break; fi; done ) &
  n=0
  while [ ! -e "$STOP" ]; do
    t=$SECONDS
    picom --config "$CONF"
    [ -e "$STOP" ] && break
    if [ $((SECONDS - t)) -lt 20 ]; then n=$((n + 1)); else n=0; fi
    if [ $n -ge 3 ]; then touch "$HONG"; break; fi   # sập 3 lần liên tiếp: thôi
    sleep 1
  done
  rm -f "${STOP:?}"; xfwm true; doi_xfwm4 on;;
esac
exit 0
