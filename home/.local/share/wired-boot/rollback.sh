#!/usr/bin/env bash
# Откат тем Wired (от root): Plymouth — прежняя тема; Limine — глобальные параметры из резервной копии,
# записи ядер берутся из текущего файла (они могли обновиться после установки темы).
set -euo pipefail
for f in /boot/limine.conf /boot/limine/limine.conf /boot/EFI/limine/limine.conf; do
    [[ -f $f && -f $f.bak-wired ]] || continue
    python3 -I - "$f" "$f.bak-wired" <<'PY'
import sys
cur, bak = (open(p).read().split("\n") for p in sys.argv[1:3])
cut = lambda ls: next((i for i, l in enumerate(ls) if l.lstrip().startswith("/")), len(ls))
open(sys.argv[1], "w").write("\n".join(bak[:cut(bak)] + cur[cut(cur):]))
PY
    rm -f "$(dirname "$f")/wired-boot.png"
done
cp /etc/plymouth/plymouthd.conf.bak-wired /etc/plymouth/plymouthd.conf
limine-mkinitcpio
echo "Откат выполнен"
