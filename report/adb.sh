#!/usr/bin/env bash
# Trợ giúp điều khiển emulator khi chụp ảnh màn hình cho báo cáo.
#   ./adb.sh shot <tên>      chụp màn hình -> img/shots/<tên>.png (+ bản xem nhanh 50%)
#   ./adb.sh tap x y         chạm (toạ độ theo bản xem nhanh, tự nhân 2)
#   ./adb.sh text "abc"      gõ chữ (ASCII)
#   ./adb.sh key BACK|ENTER|DEL
#   ./adb.sh swipe x1 y1 x2 y2 [ms]
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
DIR="$(cd "$(dirname "$0")" && pwd -W)"
mkdir -p "$DIR/img/shots" "$DIR/img/preview"
case "$1" in
  shot)
    sleep 0.8
    "$ADB" exec-out screencap -p > "$DIR/img/shots/$2.png"
    python -I -c "from PIL import Image; im=Image.open(r'$DIR/img/shots/$2.png'); im.resize((im.width//2, im.height//2)).save(r'$DIR/img/preview/$2.png')"
    echo "$DIR/img/preview/$2.png" ;;
  tap) "$ADB" shell input tap $(( $2 * 2 )) $(( $3 * 2 )) ;;
  text) "$ADB" shell input text "$2" ;;
  key) "$ADB" shell input keyevent "KEYCODE_$2" ;;
  swipe) "$ADB" shell input swipe $(( $2 * 2 )) $(( $3 * 2 )) $(( $4 * 2 )) $(( $5 * 2 )) "${6:-300}" ;;
  *) "$ADB" "$@" ;;
esac
