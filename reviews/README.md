# Ревью приложений CT07 — сводка

Технический ревью 27 приложений из `apps/`. Подробные отчёты — в отдельных md-файлах этого каталога.

Оценка — субъективная готовность к использованию на CT07 (API 23/25, 512 МБ, 240×320, только кнопки), 1–10. Оценки в таблице — по состоянию до фиксов; Critical-дефекты из списка ниже исправлены 2026-12-11.

## Сводная таблица

| Приложение | Оценка | Critical | High | Medium | Low/Nit | Отчёт |
|---|---:|---:|---:|---:|---:|---|
| T9Support | 9/10 | 0 | 0 | 0 | 6 | [t9support.md](t9support.md) |
| Key2048 | 8/10 | 0 | 0 | 1 | 13 | [2048.md](2048.md) |
| KeyBlocks | 8/10 | 0 | 1 | 3 | 13 | [blocks.md](blocks.md) |
| KeyCalc | 8/10 | 0 | 0 | 1 | 13 | [calc.md](calc.md) |
| KeyGames | 8/10 | 0 | 1 | 5 | 12 | [games.md](games.md) |
| KeyLauncher | 8/10 | 0 | 1 | 3 | 21 | [launcher.md](launcher.md) |
| KeyMusic | 8/10 | 0 | 1 | 10 | 15 | [music.md](music.md) |
| KeySnake | 8/10 | 0 | 0 | 1 | 11 | [snake.md](snake.md) |
| KeyCalendar | 7/10 | 0 | 1 | 7 | 11 | [calendar.md](calendar.md) |
| KeyCamera | 7/10 | 0 | 2 | 9 | 13 | [camera.md](camera.md) |
| KeyClock | 7/10 | 0 | 2 | 1 | 19 | [clock.md](clock.md) |
| KeyContacts | 7/10 | 0 | 2 | 12 | 15 | [contacts.md](contacts.md) |
| KeyDeepSeek | 7/10 | 0 | 4 | 12 | 14 | [deepseek.md](deepseek.md) |
| KeyFiles | 7/10 | 0 | 2 | 12 | 16 | [files.md](files.md) |
| KeyTorch | 7/10 | 1 | 1 | 7 | 14 | [flashlight.md](flashlight.md) |
| KeyGallery | 7/10 | 1 | 1 | 4 | 16 | [gallery.md](gallery.md) |
| KeyMagisk | 7/10 | 0 | 5 | 12 | 11 | [magisk.md](magisk.md) |
| KeyPhone | 7/10 | 0 | 2 | 6 | 16 | [phone.md](phone.md) |
| KeyPhoto | 7/10 | 0 | 2 | 6 | 18 | [photo.md](photo.md) |
| KeySMS | 7/10 | 0 | 2 | 13 | 16 | [sms.md](sms.md) |
| KeyBrowser | 6/10 | 0 | 3 | 11 | 11 | [browser.md](browser.md) |
| Dashchan CT07 | 6/10 | 1 | 5 | 10 | 8 | [dashchan.md](dashchan.md) |
| KeyLock | 6/10 | 1 | 3 | 6 | 10 | [lock.md](lock.md) |
| Metrolist CT07 | 6/10 | 1 | 2 | 7 | 17 | [metrolist.md](metrolist.md) |
| KeyRecorder | 6/10 | 1 | 2 | 9 | 13 | [recorder.md](recorder.md) |
| KeyGram | 6/10 | 0 | 4 | 12 | 16 | [telegram.md](telegram.md) |
| KeyVPN | 6/10 | 1 | 3 | 12 | 15 | [vpn.md](vpn.md) |

## Критичное (Critical)

- **KeyTorch** (flashlight.md): Гонка остановки камеры. 'onDestroy' на main-потоке удаляет cleanup-очередь и вызывает 'releaseCamera()', пока hw-поток может быть внутри 'Camera.open()' или 'setParameters()'. Если 'Camera.open()' завершится после 'releaseCamera()', камера откроется и TORCH включится, cleanup уже снят, 'instance' обнулён — фонарь остаётся включённым, камера занятой, повторный 'stop()' ничего не делает. При одновременном 'release()'/'setParameters()' возможен нативный крэш; та же гонка есть у 'ToneGenerator'.
- **KeyGallery** (gallery.md): Если 'viewer.open()' вызван до первой раскладки (гонка в 'openExternal': 'view.getWidth()' ещё 0), то 'fit=0', и 'while (s * 2 * fit <= 1f) s *= 2' не завершается: 's' переполняется, затем становится 0, условие всегда истинно. Io-поток навсегда занят, фото навсегда «Загрузка…», последующие загрузки не работают.
- **Dashchan CT07** (dashchan.md): APK собран с 'minSdkVersion=25', поэтому на стоковом CT07 (Android 6.0/API 23) установка невозможна. Корневой README проекта обещает приложения под API 23; в манифесте нет '<uses-sdk>', совместимость задаётся только флагами сборки. Все используемые API (LruCache, onTrimMemory, RGB_565, Theme.Material, windowLightStatusBar, usesCleartextTraffic) доступны уже в API 23.
- **KeyLock** (lock.md): 'LockService.onCreate()' всегда вызывает 'releaseEndButton()', а 'LockActivity.onCreate()' не выставляет 'end_button_behavior=2' заново (только 'MouseMode.removeSelf'). После падения/обновления/восстановления задачи при заблокированном экране красная кнопка снова становится HOME, а keyguard уже отключён — нажатие уводит на лаунчер, блокировка обходится молча.
- **Metrolist CT07** (metrolist.md): 'XrayActivity' экспортирована, а 'handleIntent()' не проверяет ни action, ни схему, ни вызывающий пакет. Любое приложение может явным intent передать 'vless://...' или 'https://attacker/sub': первый сразу добавляется и включается, второй скачивается как подписка (SSRF/загрузка произвольного конфига) и тоже запускает прокси. Пользовательского подтверждения нет; на API 25 background activity start не ограничен.
- **KeyRecorder** (recorder.md): В список записей попадает файл, который пишется прямо сейчас ('.aac' создан 'FileOutputStream' и уже виден 'Store.scan'). Во время записи можно открыть список, вызвать меню и выбрать «Удалить»; 'deleteSelected()' удалит активный файл, а 'AacRecorder' продолжит писать в уже удалённый inode. На остановке 'file.exists()' будет 'false', запись пропадёт, а UI зависнет (см. #2). Это реальная потеря данных.
- **KeyVPN** (vpn.md): 'VpnActivity' экспортирована и принимает 'text'/'file'/VIEW без проверки отправителя. 'importText()' → 'Store.add()' делает новый сервер текущим, а 'reconnectIfChanged()' при активном VPN сразу перезапускает туннель. Любое приложение или ссылка может подменить сервер (вплоть до произвольного JSON-конфига) и направить трафик через злоумышленника.

## Высокий приоритет (High)

- **KeyBlocks** (blocks.md): **Долгое OK (сброс) не реализовано.** Нет 'startTracking()' и 'onKeyLongPress()': удержание OK даёт только первый поворот, никакого сброса игры/рекордов нет.
- **KeyGames** (games.md): Дино и Flappy Bird не сохраняют текущую игру: в prefs только 'best' и 'palette', 'onCreate' всегда открывает меню, 'save()' не пишет игровое состояние. После «К играм», смены конфигурации/fontScale или убийства процесса забег теряется, хотя 'README.md:18' обещает сохранение позиции для каждой игры.
- **KeyLauncher** (launcher.md): 'lockScreen()' запускает 'ACTION_ADD_DEVICE_ADMIN' через 'start()', который всегда добавляет 'FLAG_ACTIVITY_NEW_TASK'. На API 25 'DeviceAdminAdd' пишет в лог 'Cannot start ADD_DEVICE_ADMIN as a new task' и сразу закрывается. Если админ не активирован заранее ('install.sh'/'dpm'), красная кнопка молча ничего не делает. Проверено на эмуляторе.
- **KeyMusic** (music.md): 'onCreate()' синхронно вызывает 'restore()', а тот — 'Library.byIds()': до 5 MediaStore-запросов по 200 id в главном потоке. При очереди до 1000 треков и медленной adoptable-SD это заметный jank, а на плохом провайдере — риск ANR на старте.
- **KeyCalendar** (calendar.md): Результат 'cr.update()' не проверяется: если событие уже удалено или update вернул 0 строк (гонка с sync/другим приложением), 'save()' возвращает id и UI пишет «Сохранено». Удаление/вставка напоминаний тоже выполняются без проверки результата.
- **KeyCamera** (camera.md): Runtime-права запрашиваются только если не выдан CAMERA. Если камера уже разрешена, а WRITE/READ нет, приложение больше никогда их не просит: снимки не сохраняются, «Повторить» не показывает диалог. RECORD_AUDIO при этом просится на старте, хотя нужен только для видео.
- **KeyClock** (clock.md): 'AlarmReceiver' экспортирован и не проверяет, что 'id' действительно наступил: 'main = st.find(id)' находится до цикла проверки 'due', поэтому 'RingService.startAlarm(main.id)' запускается даже когда ни один будильник не должен звонить. Любое приложение или adb может прислать 'io.github.keyclock.ALARM' с существующим id и произвольным 'time' — зазвонит выключенный/одноразовый будильник или будильник, назначенный на другое время. 'ACTION_TIMER' аналогично позволяет досрочно завершить работающий таймер. На эмуляторе будильник на 23:59 зазвонил после broadcast в 20:25. Дополнительно 'fired=0' совпадает с 'snoozeAt=0' у всех обычных будильников.
- **KeyContacts** (contacts.md): **Карточка показывает только один raw-контакт.** После выбора 'd.rawId' цикл по 'Data' пропускает строки других raw ('c.getLong(6) != d.rawId'). У агрегированного контакта (локальный + SIM/Google/WhatsApp, повторный импорт, копирование SIM) список показывает все номера из 'Phone.CONTENT_URI', а карточка — только один raw: возможны «Нет номеров», неполный набор полей, неудачный 'PICK' и дубли при правке.
- **KeyDeepSeek** (deepseek.md): QR без подтверждения перезаписывает 'key'/'endpoint'/'model'. Вредоносный QR может указать чужой endpoint, и следующий запрос унесёт 'Authorization: Bearer <key>'. 'parseQr' также принимает любой 12+ символьный токен.
- **KeyFiles** (files.md): 'walk()', 'copyTree()' и 'deleteTree()' рекурсивно идут по 'File.isDirectory()', а он следует symlink. Копирование папки со ссылкой на саму себя зацикливается/заполняет диск, удаление папки со ссылкой удаляет содержимое цели. На FAT ссылок нет, но на adoptable ext4 и при просмотре root они возможны.
- **KeyMagisk** (magisk.md): 'exec()' читает 'out.readLine()' без таймаута; 'open()' может зависнуть, если su ждёт ответа менеджера, а install/action/'cat' — на одной команде. Шелл один и сериализован, экран вывода блокирует BACK, отмены нет.
- **KeyPhone** (phone.md): При двух SIM и настройке «спрашивать» (по умолчанию 'prefs.sim=0') **любой** номер, включая 112/911/102/103, уходит в диалог «Позвонить с». Экстренный вызов откладывается на выбор SIM; при фиксированной SIM в 'placeCall()' передаётся 'EXTRA_PHONE_ACCOUNT_HANDLE', хотя экстренный вызов не должен зависеть от аккаунта.
- **KeyPhoto** (photo.md): Во время сохранения 'saving' проверяется только в 'onKeyDown' (':559'). 'onKeyUp' продолжает выполнять 'back()', открывать меню и снимать 'compare'/'okDown'. Back сразу после «Сохранить» открывает диалог выхода, может вызвать 'closeEditor()' → 'edit.release()' и 'renderFull()' на фоне; результат/файл теряются, а после гонки выставляется 'view.dirty=false'.
- **KeySMS** (sms.md): При двух SIM и 'prefs.sim=0' (значение по умолчанию) 'send()' открывает 'SHEET_SIM', **не закрывая** 'edit'. 'dispatchKeyEvent()' при 'edit != null' перехватывает D-pad/OK/BACK и не даёт 'sheetKeyDown()', а сам 'EditText' — отдельный child над 'SmsView' — рисуется поверх панели. Выбрать SIM с клавиатуры невозможно; помогает только MENU (закрыть ввод), после чего панель появляется.
- **KeyBrowser** (browser.md): Activity экспортирована, а 'handleIntent()' передаёт 'i.getDataString()' в 'load()' без проверки схемы. Явный intent от любого установленного приложения с 'javascript:...' выполнит JS в текущей открытой странице (кража DOM/сессии, действия от имени пользователя), с 'file://'/'content://' — покажет локальные файлы. Фильтр 'http/https' в манифесте явные intent'ы не ограничивает; 'ACTION_WEB_SEARCH' также проходит через 'Store.toUrl()' и может вернуть 'javascript:'/'file:'.
- **KeyGram** (telegram.md): 'databaseEncryptionKey = new byte[0]': база TDLib ('files/td') не шифруется. В ней лежат auth key сессии, контакты, чаты и сообщения. На CT07 с root/Magisk и permissive SELinux любой root-процесс или 'adb root' может скопировать сессию; на обычном телефоне защищает только sandbox.

## Итоги

- Приложений: 27; средняя оценка: 7.1/10.
- С Critical: 7; с High (без Critical): 16.
- Оценка 9–10: 1; 8: 7; 7: 12; 6 и ниже: 7.

## Исправление Critical (2026-12-11)

| Приложение | Исправление | Сборка |
|---|---|---|
| KeyTorch | камера/ToneGenerator только на hw-потоке, финальный release через `CountDownLatch`, `stopping`-флаг, `stopSelfResult()` | OK, 41 537 Б |
| KeyGallery | viewer только после раскладки, fallback-размеры и защита `fit`/NaN в `decodeBase` | OK, 61 941 Б |
| Dashchan CT07 | minSdk/target 23 + `<uses-sdk>`, TLS с ISRG Root X1; проверено на эмуляторе API 23 | OK, 37 434 Б |
| KeyLock | persisted-флаг `locked`, `holdEndButton()` в `onCreate/onResume`, возврат замка сервисом | OK, 29 173 Б |
| Metrolist CT07 | `XrayActivity` принимает только `ACTION_VIEW` с whitelist схем и подтверждением, без автоимпорта и включения прокси | OK, 40 047 964 Б |
| KeyRecorder | активная запись исключена из списка, удаление/отправка защищены | OK, 45 631 Б |
| KeyVPN | снаружи только `ACTION_VIEW` с whitelist схем, импорт через подтверждение, без автопереподключения | OK, 12 391 224 Б |

Коммиты и пуши не делались; на реальном CT07 исправления не устанавливались (Dashchan проверен на AOSP-эмуляторе API 23, остальные — сборкой). High/Medium-пункты отчётов остаются в силе.

Отчёты писались по исходникам; сборка проверялась там, где это указано в файле. На реальном CT07 приложения в ходе ревью не запускались (в adb был только эмулятор), поэтому device-специфичные выводы помечены в отчётах отдельно.
