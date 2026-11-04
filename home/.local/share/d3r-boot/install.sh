#!/usr/bin/env bash
# Установка тем D3R: Plymouth (заставка загрузки) и Limine (меню загрузчика). Запускается от root через pkexec.
set -euo pipefail
ST="$1"
exec > >(tee "$ST/install.log") 2>&1

CONF=""
for f in /boot/limine.conf /boot/limine/limine.conf /boot/EFI/limine/limine.conf; do
    [[ -f $f ]] && { CONF=$f; break; }
done
[[ -n $CONF ]] || { echo "limine.conf не найден"; exit 1; }
echo "== limine.conf: $CONF"

echo "== резервные копии"
cp -n "$CONF" "$CONF.bak-wired"
cp -n /etc/plymouth/plymouthd.conf /etc/plymouth/plymouthd.conf.bak-wired

echo "== тема Plymouth"
install -d -m 755 /usr/share/plymouth/themes/d3r
install -m 644 "$ST"/plymouth/d3r/* /usr/share/plymouth/themes/d3r/
plymouth-set-default-theme d3r
grep -n "^Theme" /etc/plymouth/plymouthd.conf

echo "== Limine: обои и цвета"
install -m 644 "$ST/d3r-boot.png" "$(dirname "$CONF")/d3r-boot.png"
python3 -I "$ST/limine_edit.py" "$CONF"

echo "== уборка: тема и картинка с прежним именем wired (новые уже на месте)"
[[ -f /usr/share/plymouth/themes/d3r/d3r.plymouth ]] && rm -rf /usr/share/plymouth/themes/wired
[[ -f "$(dirname "$CONF")/d3r-boot.png" ]] && rm -f "$(dirname "$CONF")/wired-boot.png"

echo "== пересборка initramfs (заодно обновляет контрольные суммы в limine.conf)"
limine-mkinitcpio
limine-enroll-config || true   # при выключенной привязке конфига ничего не делает

echo "== проверка"
sed -n '/# --- D3R theme ---/,/^$/p' "$CONF"
grep -c "^\s*/" "$CONF" | sed 's/^/записей загрузки: /'
echo DONE
