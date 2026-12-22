#!/bin/bash
# Bo tròn cả bốn góc cửa sổ bằng picom (thay phần hiệu ứng của xfwm4).
#   mac-ui-hieu-ung.sh bat   bật (cũng chạy lúc đăng nhập nếu đang bật)
#   mac-ui-hieu-ung.sh tat   tắt, quay về hiệu ứng của xfwm4
# Nếu picom không chạy được hoặc sập liên tục, tự quay về hiệu ứng của xfwm4 để thanh trên và dock không bị nền đen.
CONF="$HOME/.config/picom/giao-dien-mac.conf"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/giao-dien-mac"
STOP="${XDG_RUNTIME_DIR:-/tmp}/mac-ui-picom-tat${DISPLAY//[^0-9]/-}"
xfwm(){ xfconf-query -c xfwm4 -p /general/use_compositing -n -t bool -s "$1"; }
dang_chay(){ pgrep -u "$USER" -f "^picom --config $CONF$" >/dev/null; }

case "${1:-bat}" in
tat)
  rm -f "${STATE:?}/picom-bat"; touch "$STOP"
  pkill -u "$USER" -f "^picom --config $CONF$"; sleep 0.5
  xfwm true;;
bat)
  if ! command -v picom >/dev/null || [ ! -e "$CONF" ]; then
    if [ -e "$STATE/picom-bat" ]; then rm -f "${STATE:?}/picom-bat"; xfwm true; fi   # picom đã bị gỡ
    exit 0
  fi
  mkdir -p "$STATE"; touch "$STATE/picom-bat"
  dang_chay && exit 0
  systemd-run --user --collect --quiet -p KillMode=process -E DISPLAY="$DISPLAY" ${XAUTHORITY:+-E XAUTHORITY="$XAUTHORITY"} "$0" giam-sat 2>/dev/null \
    || setsid -f "$0" giam-sat >/dev/null 2>&1 </dev/null;;
giam-sat)
  rm -f "${STOP:?}"; xfwm false; sleep 1
  n=0
  while [ ! -e "$STOP" ]; do
    t=$SECONDS
    picom --config "$CONF"
    [ -e "$STOP" ] && break
    if [ $((SECONDS - t)) -lt 20 ]; then n=$((n + 1)); else n=0; fi
    if [ $n -ge 3 ]; then break; fi   # sập 3 lần liên tiếp: thôi
    sleep 1
  done
  rm -f "${STOP:?}"; xfwm true;;
esac
exit 0
