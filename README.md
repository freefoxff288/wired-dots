# D3R — present day, present time

Тема рабочего стола в стиле *Serial Experiments Lain* для CachyOS + KDE Plasma 6 (Wayland).

**Что внутри:** цветовая схема и GTK, экран блокировки и заставка загрузки Plasma, виджеты (часы, мониторинг, wires, карта сети, лог, осциллограф),
иконки D3R Icons (char-white в градиенте палитры + свои для Claude и Obsidian), живые обои D3R Live (шейдер: зерно, развёртка, мигание проводов, глитч), звуковая тема d3r, D3R-уведомления (эффект KWin), фон меню Limine со стеклянной панелью, эффекты KWin (глитч открытия/закрытия, сворачивание), курсор, Plymouth + Limine, терминал (starship, kitty, Konsole, `d3rfetch`/`pokefetch` с анимированными логотипами),
Clawd на панели, всплывающий плеер D3R Player (Meta+M), лаунчер navi (Alt+Space), D3R Mixer (Meta+S) и D3R Net — Wi-Fi, VPN, Bluetooth (Meta+N): все всплывающие окна живут в одном фоновом процессе `d3r-shell`; приложения на общей библиотеке интерфейса `d3r-ui` — D3R Files (файлы), D3R Control (тема, службы, хоткеи) и D3R Study (заметки, помидоро, часы кода), D3R Tasks — диспетчер задач (Ctrl+Shift+Esc); скринсейвер через 5 минут бездействия (`d3r-saver on|off|test`), эффект «выключение ЭЛТ» со звуком перед выключением ПК и экран выключения в Plymouth, темы для YouTube в Firefox, Steam (Millennium) и Telegram.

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
- API-ключ Syncthing приставки (`~/.config/d3r-feed/config.json`) — `install.sh` спросит его.
- Ключи и связки устройств Syncthing — устройства связываются заново.

## Откат отдельных частей
- загрузка: `pkexec ~/.local/share/d3r-boot/rollback.sh`
- Clawd: `clawd off`
- экран блокировки: удалить `~/.config/systemd/user/plasma-kwin_wayland.service.d/d3r-lockscreen.conf`, перелогиниться
- эффекты KWin: Параметры → Эффекты рабочего стола
