#!/usr/bin/env bash
# Развернуть Wired после переустановки CachyOS + KDE Plasma. Запускать в обычном терминале (kitty/Konsole), не от root.
set -euo pipefail
cd "$(dirname "$0")"
[ "$EUID" -ne 0 ] || { echo "запускай без sudo"; exit 1; }

echo "── 1/6 пакеты"
paru -S --needed starship fastfetch kitty ttf-firacode-nerd syncthing layer-shell-qt \
    imagemagick plymouth swayidle qt6-multimedia ffmpeg pokemon-colorscripts-git char-white capitaine-cursors millennium-bin

echo "── 2/6 файлы"
systemctl --user stop plasma-plasmashell 2>/dev/null || true   # иначе Plasma перезапишет свои конфиги при выходе
rsync -a home/ "$HOME/"
ln -sfn "$HOME/.local/share/icons/Wired" "$HOME/.icons/Wired" 2>/dev/null || { mkdir -p "$HOME/.icons"; ln -sfn "$HOME/.local/share/icons/Wired" "$HOME/.icons/Wired"; }
chmod +x "$HOME"/.local/bin/{wiredfetch,pokefetch,clawd,wired-feed,wired-player,navi,wired-saver,wired-shutdown}

# ключ Syncthing приставки для виджета-карты (не хранится в репозитории)
cfg="$HOME/.config/wired-feed/config.json"
if [ ! -f "$cfg" ]; then
    mkdir -p "$(dirname "$cfg")"
    read -rp "API-ключ Syncthing приставки (Enter — пропустить): " key
    printf '{"box_url": "http://192.168.220.70:8384", "box_key": "%s"}\n' "$key" > "$cfg"
    chmod 600 "$cfg"
fi

echo "── 3/6 службы"
systemctl --user daemon-reload
systemctl --user enable --now syncthing.service wired-feed.service clawd.service \
    wired-navi.service wired-screensaver.service wired-shutdown.service wired-trail.service wired-events.service wired-term-drop.service wired-theme.path
systemctl --user start plasma-plasmashell
plasma-apply-colorscheme Wired || true
python3 -I "$HOME/.local/share/wired-sounds/build.py" || true
python3 -I "$HOME/.local/share/wired-icons/build.py" && /usr/lib/plasma-changeicons Wired-Icons || true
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
    rsync -a extras/steam/wired/ "$HOME/.local/share/Steam/millennium/themes/wired/"
    echo "в Steam: настройки Millennium → Themes → Wired"
else echo "Steam ещё не запускался — запусти его один раз и повтори скрипт"; fi

echo "── 6/6 загрузка (Plymouth + Limine)"
read -rp "Поставить тему загрузки? Нужен пароль [y/N] " a
[[ $a == [yY]* ]] && pkexec "$HOME/.local/share/wired-boot/install.sh"

cat <<'MSG'

Готово. Осталось руками:
  • выйти из сеанса и зайти снова (экран блокировки и эффекты KWin применяются при входе);
  • Telegram: открыть extras/telegram/Wired.tdesktop-theme в Telegram;
  • экран входа: Параметры → Экран входа → обои ~/Изображения/wired-login.png;
  • Syncthing: заново связать устройства (ключи устройств не сохраняются).
MSG
