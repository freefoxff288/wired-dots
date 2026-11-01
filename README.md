# Wired — present day, present time

Тема рабочего стола в стиле *Serial Experiments Lain* для CachyOS + KDE Plasma 6 (Wayland).

**Что внутри:** цветовая схема и GTK, экран блокировки и заставка загрузки Plasma, виджеты (часы, мониторинг, wires, карта сети, лог, осциллограф),
иконки Wired Icons (char-white в градиенте палитры + свои для Claude и Obsidian), живые обои Wired Live (шейдер: зерно, развёртка, мигание проводов, глитч), звуковая тема wired, Wired-уведомления (эффект KWin), фон меню Limine со стеклянной панелью, эффекты KWin (глитч открытия/закрытия, сворачивание), курсор, Plymouth + Limine, терминал (starship, kitty, Konsole, `wiredfetch`/`pokefetch` с анимированными логотипами),
Clawd на панели, всплывающий плеер Wired Player (Meta+M), лаунчер navi (Alt+Space), скринсейвер через 5 минут бездействия (`wired-saver on|off|test`), эффект «выключение ЭЛТ» со звуком перед выключением ПК и экран выключения в Plymouth, темы для YouTube в Firefox, Steam (Millennium) и Telegram.

## Восстановление после переустановки

```sh
git clone https://github.com/freefoxff288/wired-dots ~/wired-dots
~/wired-dots/install.sh        # в обычном терминале, не через sudo
```
Перед этим один раз запусти Firefox и Steam, чтобы у них появились профили. После скрипта — выйти из сеанса и войти снова.

## Сохранить новые изменения

```sh
~/wired-dots/save.sh
cd ~/wired-dots && git add -A && git commit -m "обновление" && git push
```
Список сохраняемого — `paths.txt`. Добавил что-то новое в систему — допиши путь туда.

## Не хранится (специально)
- API-ключ Syncthing приставки (`~/.config/wired-feed/config.json`) — `install.sh` спросит его.
- Ключи и связки устройств Syncthing — устройства связываются заново.

## Откат отдельных частей
- загрузка: `pkexec ~/.local/share/wired-boot/rollback.sh`
- Clawd: `clawd off`
- экран блокировки: удалить `~/.config/systemd/user/plasma-kwin_wayland.service.d/wired-lockscreen.conf`, перелогиниться
- эффекты KWin: Параметры → Эффекты рабочего стола
