#!/usr/bin/env bash
# Обновить фон и оформление меню Limine (без пересборки initramfs). Запуск: pkexec ~/.local/share/d3r-boot/update-limine.sh
set -euo pipefail
ST="$(dirname "$(readlink -f "$0")")"
CONF=""
for f in /boot/limine.conf /boot/limine/limine.conf /boot/EFI/limine/limine.conf; do [[ -f $f ]] && { CONF=$f; break; }; done
[[ -n $CONF ]] || { echo "limine.conf не найден"; exit 1; }
cp "$CONF" "$CONF.bak-wired2"
install -m 644 "$ST/d3r-boot.png" "$(dirname "$CONF")/d3r-boot.png"
python3 -I "$ST/limine_edit.py" "$CONF"
sed -n '/# --- D3R theme ---/,/^$/p' "$CONF"
