#!/usr/bin/env bash
# Фон меню Limine: обои + «матовая» панель по центру (меню Limine центрируется по горизонтали).
set -euo pipefail
cd "$(dirname "$0")"
SRC="${1:-$HOME/Загрузки/Готическая синяя аниме-меланхолия.png}"
W=3440; H=1440
PX=$((W*30/100)); PW=$((W*40/100)); PY=$((H*4/100)); PH=$((H*92/100))   # панель: 30–70% по ширине
R=/usr/share/fonts/TTF/FiraCodeNerdFontMono-Regular.ttf
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
magick "$SRC" -resize ${W}x${H}^ -gravity center -extent ${W}x${H} -modulate 72 "$T/orig.png"
# раздвигаем композицию: крест — влево, лицо — вправо, чтобы оба были видны по бокам от панели
feather() {  # $1 вход, $2 выход: мягкие края по горизонтали
    local w h; read -r w h < <(magick identify -format '%w %h\n' "$1")
    magick "$1" \( -size ${h}x${w} gradient:white-black -rotate 90 -fx 'min(u,1-u)*6' \) -alpha off -compose copy_opacity -composite "$2"
}
magick "$T/orig.png" -crop $((W*15/100))x${H}+$((W*285/1000))+0 +repage "$T/cross.png"; feather "$T/cross.png" "$T/cross_f.png"
magick "$T/orig.png" -crop $((W*37/100))x${H}+$((W*49/100))+0 +repage "$T/face.png";   feather "$T/face.png"  "$T/face_f.png"
magick "$T/orig.png" "$T/cross_f.png" -geometry +$((W*165/1000))+0 -compose over -composite \
    "$T/face_f.png" -geometry +$((W*655/1000))+0 -compose over -composite "$T/base.png"
# стекло: размытый кусок + тёмно-синяя заливка + строки развёртки
magick "$T/base.png" -crop ${PW}x${PH}+${PX}+${PY} +repage -blur 0x28 \
    \( +clone -fill '#050b24' -colorize 100 \) -compose blend -define compose:args=80 -composite \
    \( -size ${PW}x${PH} xc:none -fill 'rgba(0,0,0,0.18)' -draw "$(for ((y=0; y<PH; y+=4)); do printf 'rectangle 0,%d %d,%d ' $y $PW $((y+1)); done)" \) -compose over -composite \
    "$T/glass.png"
magick -size ${PW}x${PH} xc:black -fill white -draw "roundrectangle 0,0 $((PW-1)),$((PH-1)) 18,18" "$T/mask.png"
magick "$T/glass.png" "$T/mask.png" -alpha off -compose copy_opacity -composite "$T/glass_r.png"
magick "$T/base.png" "$T/glass_r.png" -geometry +${PX}+${PY} -compose over -composite \
    -fill none -stroke 'rgba(104,152,247,0.65)' -strokewidth 2 -draw "roundrectangle $PX,$PY $((PX+PW-1)),$((PY+PH-1)) 18,18" \
    -stroke 'rgba(104,152,247,0.25)' -strokewidth 1 -draw "line $((PX+28)),$((PY+PH-58)) $((PX+PW-28)),$((PY+PH-58))" \
    -stroke none -font "$R" -pointsize 22 \
    -fill '#5f78b8' -annotate +$((PX+30))+$((PY+PH-24)) 'present day, present time' \
    -fill '#6898f7' -gravity northwest -annotate +$((PX+PW-300))+$((PY+PH-46)) 'NAVI // select layer' \
    wired-boot.png
echo "wired-boot.png готов"
