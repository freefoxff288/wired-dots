#!/usr/bin/env bash
# Развернуть D3R после переустановки CachyOS + KDE Plasma. Запускать в обычном терминале (kitty/Konsole), не от root.
set -euo pipefail
cd "$(dirname "$0")"
[ "$EUID" -ne 0 ] || { echo "запускай без sudo"; exit 1; }

echo "── 1/6 пакеты"
paru -S --needed starship fastfetch kitty ttf-firacode-nerd syncthing layer-shell-qt \
    imagemagick plymouth swayidle qt6-multimedia ffmpeg pokemon-colorscripts-git char-white capitaine-cursors millennium-bin

echo "── 2/6 файлы"
systemctl --user stop plasma-plasmashell 2>/dev/null || true   # иначе Plasma перезапишет свои конфиги при выходе
rsync -a home/ "$HOME/"
ln -sfn "$HOME/.local/share/icons/D3R" "$HOME/.icons/D3R" 2>/dev/null || { mkdir -p "$HOME/.icons"; ln -sfn "$HOME/.local/share/icons/D3R" "$HOME/.icons/D3R"; }
chmod +x "$HOME"/.local/bin/{d3rfetch,pokefetch,clawd,d3r-feed,d3r-player,navi,d3r-saver,d3r-shutdown,d3r-files,d3r-control,d3r-study,d3r-net,d3r-tasks}

# ключ Syncthing приставки для виджета-карты (не хранится в репозитории)
cfg="$HOME/.config/d3r-feed/config.json"
if [ ! -f "$cfg" ]; then
    mkdir -p "$(dirname "$cfg")"
    read -rp "API-ключ Syncthing приставки (Enter — пропустить): " key
    printf '{"box_url": "http://192.168.220.70:8384", "box_key": "%s"}\n' "$key" > "$cfg"
    chmod 600 "$cfg"
fi

echo "── 3/6 службы"
systemctl --user daemon-reload
systemctl --user enable --now syncthing.service d3r-feed.service clawd.service \
    d3r-shell.service d3r-screensaver.service d3r-shutdown.service d3r-trail.service d3r-events.service d3r-term-drop.service d3r-theme.path
systemctl --user start plasma-plasmashell
plasma-apply-colorscheme D3R || true
python3 -I "$HOME/.local/share/d3r-sounds/build.py" || true
python3 -I "$HOME/.local/share/d3r-icons/build.py" && /usr/lib/plasma-changeicons D3R-Icons || true
plasma-apply-cursortheme "$(kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme)" || true
qdbus6 org.kde.KWin /KWin reconfigure || true

echo "── 4/6 Firefox"
ff=$(ls -d "$HOME"/.config/mozilla/firefox/*.default-release 2>/dev/null | head -1 || true)
if [ -n "$ff" ]; then
    mkdir -p "$ff/chrome" && cp extras/firefox/userContent.css extras/firefox/userChrome.css "$ff/chrome/"
    grep -q legacyUserProfileCustomizations "$ff/user.js" 2>/dev/null || \
        echo 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);' >> "$ff/user.js"
    grep -q general.autoScroll "$ff/user.js" 2>/dev/null || \
        echo 'user_pref("general.autoScroll", true);' >> "$ff/user.js"
else echo "профиль Firefox не найден — запусти Firefox один раз и повтори скрипт"; fi

echo "── 5/6 Steam"
if [ -d "$HOME/.local/share/Steam" ]; then
    mkdir -p "$HOME/.local/share/Steam/millennium/themes"
    rsync -a extras/steam/d3r/ "$HOME/.local/share/Steam/millennium/themes/d3r/"
    echo "в Steam: настройки Millennium → Themes → D3R"
else echo "Steam ещё не запускался — запусти его один раз и повтори скрипт"; fi

echo "── 6/6 загрузка (Plymouth + Limine)"
read -rp "Поставить тему загрузки? Нужен пароль [y/N] " a
[[ $a == [yY]* ]] && pkexec "$HOME/.local/share/d3r-boot/install.sh" "$HOME/.local/share/d3r-boot"

cat <<'MSG'

Готово. Осталось руками:
  • выйти из сеанса и зайти снова (экран блокировки и эффекты KWin применяются при входе);
  • Telegram: открыть extras/telegram/D3R.tdesktop-theme в Telegram;
  • экран входа: Параметры → Экран входа → обои ~/Изображения/d3r-login.png;
  • Syncthing: заново связать устройства (ключи устройств не сохраняются).
MSG
