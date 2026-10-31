#!/usr/bin/env bash
# Обновить файлы темы Plymouth без пересборки initramfs (экран выключения читается с диска;
# экран загрузки обновится при следующей пересборке initramfs, например после обновления ядра).
set -euo pipefail
ST="$(dirname "$(readlink -f "$0")")"
install -d -m 755 /usr/share/plymouth/themes/wired
install -m 644 "$ST"/plymouth/wired/* /usr/share/plymouth/themes/wired/
ls /usr/share/plymouth/themes/wired
