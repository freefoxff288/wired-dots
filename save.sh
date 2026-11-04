#!/usr/bin/env bash
# Сохранить текущее состояние системы в репозиторий (потом: git commit + git push).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p home extras/firefox extras/steam extras/telegram

grep -vE '^\s*(#|$)' paths.txt | while IFS= read -r p; do
    src="$HOME/$p"
    [ -e "$src" ] || { echo "нет: ~/$p (пропускаю)"; continue; }
    mkdir -p "home/$(dirname "$p")"
    if [ -d "$src" ]; then rsync -a --delete --exclude '*.bak*' --exclude '*.orig*' --exclude old-units --exclude /code.json --exclude /focus.json "$src/" "home/$p/"
    else cp -a "$src" "home/$p"; fi
done

# Firefox: папка профиля после переустановки будет другой, поэтому храним отдельно
ff=$(ls -d "$HOME"/.config/mozilla/firefox/*.default-release 2>/dev/null | head -1 || true)
[ -n "$ff" ] && cp "$ff/chrome/userContent.css" "$ff/chrome/userChrome.css" extras/firefox/
# Steam (Millennium)
[ -d "$HOME/.local/share/Steam/millennium/themes/d3r" ] && rsync -a --delete "$HOME/.local/share/Steam/millennium/themes/d3r/" extras/steam/d3r/
# Telegram — тема импортируется вручную
[ -f "$HOME/Загрузки/D3R.tdesktop-theme" ] && cp "$HOME/Загрузки/D3R.tdesktop-theme" extras/telegram/

echo "Готово. Теперь: git add -A && git commit -m 'обновление' && git push"
