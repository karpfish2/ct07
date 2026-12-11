# Antigravity: независимый повторный аудит критических уязвимостей CT07

> Прочитай этот файл целиком, затем `reviews/README.md` и отчёты по приложениям из `reviews/`.
> Цель — не повторить первый ревью, а **независимо проверить исправления и найти критические
> уязвимости, которые первый проход мог пропустить**. Не доверяй формулировкам «исправлено»:
> смотри код, манифесты и собранные APK.

## 1. Контекст

Проект `~/projects/ct07` — приложения для кнопочного Ctyon CT07:

- железо: MT6737M, 512 МБ ОЗУ, экран 240×320 (ldpi), **без сенсора** — D-pad, OK, две софт-клавиши
  (`MENU`/`BACK`), зелёная/красная, цифры;
- сток: Android 6.0 / API 23; сейчас стоит LineageOS 14.1 / API 25, root (Magisk), SELinux permissive;
- приложения лёгкие, без AndroidX/Kotlin (кроме Metrolist), собираются без Gradle через `scripts/build.sh`;
- каждое приложение — отдельный git-репозиторий в `apps/<name>`;
- на телефоне есть root и `adb root`, поэтому **экспортированные компоненты, plaintext-секреты
  и shell-команды с root — реальный вектор атаки**, а не теоретический.

Первый проход: 27 приложений, отчёты в `reviews/*.md`, сводка в `reviews/README.md`.
Найдено 7 Critical, они исправлены 2026-12-11. Ниже — что именно изменено и что проверять.

## 2. Что сделано в первом проходе

- Ревью всех 27 приложений: `reviews/README.md` + 27 файлов.
- Исправлены 7 Critical, каждое приложение собрано; коммиты **локальные, без push**.
- На реальном CT07 ничего не устанавливалось. Dashchan проверен на AOSP-эмуляторе API 23,
  остальные — только сборкой. Это важно: device-specific баги могли остаться.

## 3. Исправления по приложениям

### 3.1 KeyTorch — `2b9860a`

Файл: `apps/flashlight/src/io/github/keytorch/TorchService.java`.

Что изменено:

- все операции с `Camera` и `ToneGenerator` перенесены на hw-поток;
- `onDestroy` ставит финальный release-Runnable в hw-очередь и ждёт его через `CountDownLatch` (таймаут 2 с);
- добавлен `volatile boolean stopping` с проверками после `Camera.open()`, `getParameters()/setParameters()`,
  `setTorchMode()`, создания `ToneGenerator` и `startTone()`;
- `instance`/`runGen` — `volatile`, `instance = null` только при `instance == this`;
- `lastStartId` + `stopSelfResult()` вместо безусловного `stopSelf()`;
- `releaseCamera()` выставляет `FLASH_MODE_OFF` перед `release()`.

Что проверять:

- нет ли всё ещё вызовов `Camera`/`ToneGenerator` с main- или binder-потока;
- гонки: `start → stop → start`, `stop → start`, повторный `onStartCommand`, `START_STICKY`;
- что будет, если `Camera.open()` или HAL зависнет дольше 2 с; не останется ли фонарь включённым;
- не удаляется ли hw-очередь раньше финального release;
- конкуренция с KeyCamera: после выхода из KeyTorch камера должна освобождаться;
- `stopSelfResult(lastStartId)` не оставляет сервис жить после stop;
- не появилось ли ANR из-за ожидания `CountDownLatch` на main.

PoC-идеи: быстрые `am startservice`/`am stopservice`, включение фонаря, `Home`, повторный запуск,
`adb shell dumpsys media.camera`, проверка `dumpsys battery`/камеры после stop.

### 3.2 KeyGallery — `f2eb7a6`

Файлы: `apps/gallery/src/io/github/keygallery/GalleryActivity.java`, `Viewer.java`.

Что изменено:

- `enterViewer()` не открывает viewer с размерами 0×0: ждёт `OnLayoutChangeListener` и передаёт реальные
  `right-left`/`bottom-top`;
- в `decodeBase()` добавлен fallback на `Resources.getSystem().getDisplayMetrics()` (и 240×320),
  защита `fit` от 0/NaN, лимит `MAX_SAMPLE = 1024`.

Что проверять:

- `ACTION_VIEW`/`REVIEW` внешнего файла сразу после холодного старта, до первой раскладки;
- `content://`, `file://`, битый/огромный файл, фото с EXIF-поворотом;
- не остался ли цикл, который может переполнить `s` или занять io-поток навсегда;
- несколько быстрых открытий подряд, поворот экрана/смена конфигурации во время загрузки;
- OOM на 512 МБ: декодирование, `inSampleSize`, LruCache;
- path traversal и произвольный доступ к файлам через внешний intent;
- не сломалась ли обычная галерея/видео.

PoC: `am start -a android.intent.action.VIEW -d 'file:///sdcard/...' -n io.github.keygallery/.GalleryActivity`
сразу после `force-stop`.

### 3.3 Dashchan CT07 — `03bc349f`

Файлы: `apps/dashchan/build.sh`, `ct07/AndroidManifest.xml`, `ct07/README.md`,
`ct07/src/.../Api.java`, `DashActivity.java`, новый `Tls.java`, новый `ct07/res/raw/roots.pem`.

Что изменено:

- minSdk/targetSdk = 23, добавлен явный `<uses-sdk>`;
- TLS: системные корни `AndroidCAStore` + ISRG Root X1 из `res/raw/roots.pem` через
  `TrustManagerFactory`/`SSLContext`/`SSLSocketFactory`; hostname verification штатная;
- `Api.init(Context)` и установка `Tls.socketFactory()` на каждый `HttpsURLConnection`;
- в APK добавлен `roots.pem` (ISRG Root X1, 2068 байт).

Что проверять:

- действительно ли `minSdk=23` в собранном APK (`aapt2 dump badging`, `apkanalyzer`);
- TrustManager: не доверяет ли «всему», проверяется ли цепочка, hostname, срок действия;
- корректно ли объединяются системные корни и `roots.pem` (не заменяют ли друг друга);
- API 23: `AndroidCAStore` + кастомный trust; поведение на стоковой прошивке, а не только на эмуляторе;
- нет ли cleartext/http-запросов, редиректов, SSL downgrade;
- широкий `VIEW`-фильтр: не перехватывает ли все http/https ссылки и не открывает ли произвольные URL;
- path traversal в кэше картинок, XSS (WebView нет), память на длинных тредах/крупных JSON;
- отмена сетевых запросов и синхронная раскладка каталога на UI.

PoC: установка на API 23, `HttpsURLConnection` к `https://letsencrypt.org/` с обычным и кастомным
socket factory; проверка `am start -a VIEW -d 'https://...'`.

### 3.4 KeyLock — `61f87a3`

Файлы: `apps/lock/src/io/github/keylock/Lock.java`, `LockActivity.java`, `LockService.java`.

Что изменено:

- persisted-флаг `locked` в prefs: ставится в `Lock.lock()`, снимается только в `Lock.unlock()`;
- `LockActivity.onCreate()`/`onResume()` всегда вызывают `Lock.holdEndButton(this)`;
- `LockService` при `locked` снова показывает замок в `onCreate()`/`onStartCommand()` (в т.ч. `null` intent,
  `START_STICKY`, `MY_PACKAGE_REPLACED`);
- убран безусловный `releaseEndButton()` из `LockService.onCreate()`;
- `releaseEndButton()` остаётся только в `unlock()`.

Что проверять:

- обход блокировки: красная кнопка (HOME) после `force-stop`, падения, обновления, перезагрузки,
  восстановления задачи, смены конфигурации;
- `settings get system end_button_behavior` — действительно ли 2, пока замок показан;
- не сбрасывает ли `LockService` режим кнопки сам;
- `locked` в prefs: можно ли подделать/сбросить из другого приложения или adb;
- возврат замка после звонка, будильника, камеры, уведомления;
- keyguard/DeviceAdmin backstop: что будет, если SystemUI перезапустится;
- BACK/MENU/CALL/ENDCALL/долгое `*` — не проваливаются ли в лаунчер;
- экран блокировки не показывает ли чужие уведомления/медиа-метаданные.

PoC: `am force-stop io.github.keylock`, затем `LockActivity` через `am start`, проверить HOME и
`end_button_behavior`; перезагрузка; `pm clear` (не на реальном телефоне без согласия).

### 3.5 Metrolist CT07 — `b843d6f67`

Файлы (все добавлены как новые, т.к. ветка `ct07` ранее не коммитилась):

- `androidApp/src/main/java/com/metrolist/android/xray/XrayActivity.java`
- `androidApp/src/main/java/com/metrolist/android/xray/VpnLinks.java`
- `androidApp/src/main/res/values/xray_strings.xml`
- `androidApp/src/main/res/values-ru/xray_strings.xml`
- `androidApp/src/ct07/AndroidManifest.xml`

Что изменено:

- `XrayActivity` принимает только `ACTION_VIEW` с data-схемой из whitelist
  (`vless`, `vmess`, `trojan`, `ss`, `hysteria2`, `hy2`);
- `http(s)`-подписки, неизвестные action и extras `text`/`file`/`EXTRA_TEXT`/`EXTRA_STREAM`
  от чужих пакетов игнорируются;
- внешняя ссылка не импортируется и не включает прокси: показывается диалог «Добавить сервер?»
  с протоколом, адресом и security; импорт только по OK, без запуска/переключения;
- в манифесте `exported=true` сохранён только для `ACTION_VIEW` + шесть схем.

Что проверять:

- явный intent мимо фильтра: `-n com.metrolist.music.ct07/com.metrolist.android.xray.XrayActivity`
  с `vless://`, `https://`, `file://`, `javascript:`, мусорной схемой;
- `getCallingPackage()`: null для adb/неявных вызовов — не становится ли это обходом;
- диалог подтверждения: можно ли закрыть/обойти BACK/поворотом/повторным intent, не начинается ли
  импорт до OK;
- не запускается ли прокси/`XrayService` автоматически после импорта;
- парсер ссылок: переполнения, `URLDecoder`, вложенные `?`/`#`, юникод, очень длинные строки,
  JSON-конфиг через QR;
- SSRF: может ли внешний `https`-intent инициировать загрузку подписки;
- `strict`-режим: не остаётся ли приложение без сети после ошибки Xray (High, не закрыт);
- plaintext-секреты и backup (High, не закрыт); WebView-вход `:login`; cookie/токен.

Важно: в рабочем дереве Metrolist остаются незакоммиченные файлы форка. Ревьюить нужно **рабочее
дерево**, а не только коммит `b843d6f67`; при этом не путать уже существовавшие изменения с фиксом.

### 3.6 KeyRecorder — `5e7e342`

Файлы: `apps/recorder/src/io/github/keyrec/RecorderActivity.java`, `Store.java`.

Что изменено:

- `Store.scan(File skip)` пропускает файл текущей записи (сравнение по абсолютному пути);
- `rescan()` передаёт `RecordService.current().file`;
- для активного файла нет пунктов «Удалить»/«Отправить», заголовок «· пишется»;
- `deleteSelected()` и `share()` защищены проверкой `isActive(r.file)`; показывается
  «Запись ещё идёт — сначала остановите».

Что проверять:

- гонка `scan()` и старта/останова записи; `current()` == null; смена файла;
- сравнение путей: абсолютный путь vs canonical, symlink, `/sdcard` vs `/storage/emulated/0`;
- можно ли удалить активный файл через другое приложение, `MediaStore`, adb или share;
- что происходит при остановке записи без файла (High #2 — «Сохранение…» навсегда, не закрыт);
- перезапуск процесса/сервиса во время записи, звонок, нехватка места;
- потеря данных при удалении/переименовании; список не должен выглядеть пустым без объяснения;
- path traversal при выборе файла, `RECORD_SOUND` intent.

### 3.7 KeyVPN — `1eadcd8`

Файлы: `apps/vpn/AndroidManifest.xml`, `README.md`, `src/io/github/keyvpn/Links.java`,
`Store.java`, `VpnActivity.java`, `tools/mkqr/main.go`.

Что изменено:

- снаружи остался только `ACTION_VIEW` с `vless`, `vmess`, `trojan`, `ss`, `hysteria2`; `hy2://`
  и `SEND`/`text`/`file` убраны;
- проверка action, отказ для `SEND`/`text`/`file`, вычистка extras, `getCallingPackage()`;
- импорт только через `SHEET_IMPORT` с протоколом/адресом/security; `Store.add()` только после OK;
- `reconnectIfChanged()` удалён: импорт не переключает текущий сервер и не перезапускает туннель;
- `Store.add()` сохраняет текущий сервер, а не назначает первый добавленный;
- для подписки — двухступенчатое подтверждение (URL → список серверов).

Что проверять:

- явный intent на `io.github.keyvpn/.VpnActivity` с `vless://`, `https://`, `text`, `file`, мусором;
- обход подтверждения: BACK/поворот/повторный intent, автозапуск после импорта;
- парсер ссылок/подписок: инъекции, переполнения, `URLDecoder`, очень длинные строки, JSON;
- `reverse`/outbound в JSON (High #2 — не закрыт), `http://`-подписки и редиректы (High #3);
- kill switch при убийстве `:vpn` (High #4), DNS leak, IPv6, `allowInsecure`;
- хранение ключей/подписок в plaintext, backup, exported-компоненты;
- TUN fd, `addDisallowedApplication`, утечка трафика мимо туннеля;
- QR-парсинг и камера.

PoC: `adb shell am start -a android.intent.action.VIEW -d 'vless://...' -n io.github.keyvpn/.VpnActivity`;
`--es text '...'` должен быть отвергнут.

## 4. Сквозной чек-лист по всем 27 приложениям

Даже если приложение не в списке выше, проверь:

1. **Экспортированные компоненты** (`activity`, `service`, `receiver`, `provider`): `exported`, intent
   filters, явные intent, `getCallingPackage()`, проверка action/схемы/data, отказ от `text`/`file`.
2. **PendingIntent**: mutability/`FLAG_IMMUTABLE`, пустой base intent, подмена extras.
3. **Файлы и URI**: `FileProvider`, path traversal, `file://` извне, symlink, `../`, произвольный
   `EXTRA_OUTPUT`, запись в чужие каталоги.
4. **WebView**: `addJavascriptInterface`, `setAllowFileAccess`, mixed content, `javascript:`/`file:`
   intent, TLS-обход (`KeyBrowser`), утечка cookie/сессии.
5. **Секреты**: API-ключи, токены, TDLib-сессия, VPN-конфиги, `SharedPreferences`/файлы/backup,
   логирование, экспорт в QR/буфер.
6. **Root/shell**: `su -c`, экранирование аргументов, инъекции, таймауты, жизнь root-шелла
   (`KeyMagisk`).
7. **SQL/провайдеры**: `CalendarContract`, `ContactsContract`, `MediaStore`, `Sms`, `CallLog`:
   SQL-инъекции, projection/selection извне, Cursor leak, права.
8. **Сеть/TLS**: trust-all, отключённый hostname verification, отзыв, HTTP, редиректы, SSRF,
   DNS leak, proxy bypass.
9. **Крипто**: режимы, IV, ключи в коде, `SecureRandom`, plaintext.
10. **DoS на 512 МБ**: бесконечные циклы, OOM, ANR, блокировка io/main-потока, огромные JSON/фото.
11. **Кнопки**: BACK/MENU/CALL/ENDCALL/HOME не должны обходить защиту или уводить в чужие экраны.
12. **Разрешения**: лишние dangerous-права, runtime-flow, отказ в праве не должен ломать безопасный
    сценарий молча.

## 5. Известные незакрытые High (не считать новыми Critical, но проверить)

- KeyVPN: `http://`-подписки/редиректы, `reverse` в JSON, отсутствие kill switch.
- Metrolist: `strict`-режим оставляет без сети, подписка без лимита размера, plaintext-секреты/backup.
- KeyRecorder: завершение без файла навсегда оставляет «Сохранение…».
- KeyLock: возврат после звонка/будильника, отсутствие DeviceAdmin/keyguard-backstop.
- KeyTorch: Camera1 вместо Camera2 `setTorchMode`, дрейф таймингов.
- KeyGallery: чёрное видео на 7.1.2, неограниченный Crop/OOM.
- Dashchan: память на длинных тредах, отмена запросов, широкий VIEW-фильтр.
- KeyGram: незашифрованная сессия TDLib/VPN-ключи, SurfaceView без `PorterDuff.CLEAR`.
- KeyClock: экспортированный `AlarmReceiver` запускает звонок по любому id.
- KeyPhone: экстренный вызов через выбор SIM, набор без `READ_CALL_LOG`.
- KeySMS: панель SIM поверх `EditText`, отправка в `HandlerThread` Activity.
- KeyLauncher: `DeviceAdminAdd` с `FLAG_ACTIVITY_NEW_TASK`.
- KeyBrowser: `javascript:` из внешнего intent, ослабленный TLS-fallback.
- KeyMagisk: `readLine()` без таймаута, `magisk --sqlite` с кодом 0 при ошибке.
- KeyContacts/KeyFiles/KeyMusic/KeyCalendar/KeyCamera/KeyPhoto/KeyDeepSeek — см. соответствующие
  `reviews/*.md`.

Если считаешь какой-то из этих пунктов Critical — обоснуй сценарием эксплуатации.

## 6. Правила

- **Только ревью, без правок кода.** Не коммить, не пушить, не менять версии.
- Не устанавливать на реальный CT07 без явного согласия владельца. Эмулятор API 23/25 — можно.
- Не выполнять опасные команды (`pm uninstall`, `pm clear`, `settings put`, `dpm`, `reboot`) на телефоне.
- Для PoC использовать `adb shell am start ...` с явным компонентом; помнить, что `am start` с неявным
  `GET_CONTENT` на этой прошивке падает.
- Учитывать, что на телефоне root/Magisk и SELinux permissive: компрометация любого приложения
  с `su`-доступом = компрометация устройства.
- Не доверять отчётам первого прохода: проверять код, манифест и APK.

## 7. Сборка и проверка

```sh
# Key*-приложения (без Gradle)
cd ~/projects/ct07/apps/<app> && ./build.sh
# APK: build/app.apk

# Dashchan CT07
cd ~/projects/ct07/apps/dashchan && ./build.sh
# APK: ct07/build/Dashchan-CT07.apk

# Metrolist CT07 (Gradle, JDK 25, Android SDK 37)
cd ~/projects/ct07/apps/metrolist && ct07/build.sh
# APK: ct07/out/Metrolist-CT07.apk
```

Проверка APK:

```sh
aapt2 dump badging build/app.apk | head -5
apkanalyzer manifest print build/app.apk | head -50
apksigner verify --print-certs build/app.apk
```

Эмулятор CT07: `scripts/emu-ct07.sh <apk>` (240×320, 120 dpi). Для Dashchan есть
`apps/dashchan/emu-ct07.sh` (всегда `emulator-5554`).

## 8. Формат результата

Запиши отчёт в `reviews/ANTIGRAVITY-SECURITY-REVIEW.md` (не коммить):

1. **Вердикт по каждому из 7 фиксов**: закрыт / закрыт частично / не закрыт / внесена новая проблема.
2. **Таблица Critical**: `# | Приложение | Файл:строка | Сценарий эксплуатации | PoC | Статус | Как исправить`.
3. **Новые Critical, которых не было в первом проходе** — если есть, с максимальной серьёзностью.
4. **Проверка регрессий**: что сломалось или стало хуже после фиксов.
5. **Список проверенного** (файлы/APK/эмуляторы) и **что не проверено**.
6. **Итог**: можно ли считать критические уязвимости закрытыми; что блокирует публикацию.

Серьёзность: Critical — обход блокировки/подмена VPN/кража сессии или ключей/потеря данных/
RCE или root-инъекция/установка невозможна на целевой API. High — серьёзно, но требует
нетипичных условий. Medium/Low/Nit — как в первом проходе.
