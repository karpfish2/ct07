# Debloat Ctyon CT07: что сделано и как это повторить

Журнал ручного debloat от 2026-11-30. По нему потом можно написать скрипт-деблоатер.
Устройство: Ctyon CT07, Android 6.0 (API 23), прошивка `F1_S1_180716`, adb serial `0123456789ABCDEF`.

## Файлы в этой папке

| Файл | Что это |
|---|---|
| `ct07-debloat.sh` | **Скрипт-деблоатер**: ставит Key*, удаляет стоковое, включает adoptable SD. См. раздел «Скрипт» в конце |
| `remove_list.txt` | Журнал: пакеты, удалённые с телефона вручную, по одному в строке (актуальные списки — в скрипте) |
| `packages_all.txt` | `pm list packages -f -u` до удаления (вместе с ранее удалённым стоковым лаунчером) |
| `packages_installed.txt` | `pm list packages -f` до удаления: путь к APK и имя пакета |
| `packages_3rd.txt` | сторонние пакеты (`-3`): KeyCalc и KeyLauncher |
| `backup/<pkg>.apk` | APK каждого удалённого пакета, выгружены до удаления (42 МБ) |
| `sdcard_backup/` | содержимое SD-карты до форматирования |
| `uninstall_log*.txt` | вывод `pm uninstall` по каждому пакету |

## Последовательность шагов

### 0. Проверка устройства
```sh
export ANDROID_SERIAL=0123456789ABCDEF      # чтобы не попасть в эмулятор
adb devices -l                              # должна быть строка model:CT07
adb shell getprop ro.build.display.id       # F1_S1_180716
adb shell getprop ro.build.version.release  # 6.0
```

### 1. Снимок списка пакетов
```sh
adb shell pm list packages -f -u > packages_all.txt
adb shell pm list packages -f    > packages_installed.txt
adb shell pm list packages -3    > packages_3rd.txt
```
Формат строки: `package:/system/app/Calculator/Calculator.apk=com.sprd.sprdcalculator`.
Путь к APK: `sed 's/^package://; s/=.*//'`, имя пакета: `sed 's/.*=//'`.
Пакеты, удалённые раньше, видны как разница между `-u` и списком без `-u`.

### 2. Сохранение APK удаляемых пакетов
```sh
mkdir -p backup
while read p; do
  apk=$(grep "=$p\$" packages_installed.txt | sed 's/^package://; s/=.*//')
  adb pull "$apk" "backup/$p.apk"
done < remove_list.txt
```

### 3. Замена калькулятора
KeyCalc (`~/projects/ct07/apps/calc`, пакет `io.github.keycalc`) был установлен заранее.
Стоковый `com.sprd.sprdcalculator` удаляется вместе с остальными пакетами на следующем шаге.
В скрипте сначала проверять `pm list packages io.github.keycalc` и только потом удалять стоковый.

### 4. Удаление пакетов
```sh
while read p; do
  r=$(adb shell -n pm uninstall -k --user 0 "$p" </dev/null | tr -d '\r')
  echo "$p: $r"
done < remove_list.txt | tee uninstall_log.txt
# проверка: ни одного пакета из списка не должно остаться
adb shell pm list packages | tr -d '\r' | sed 's/package://' | grep -xF -f remove_list.txt
```
Результат: удалены все 32, каждый ответил `Success`.

### 5. SD-карта во внутреннюю память (adoptable storage)
```sh
adb shell sm list-disks                  # -> disk:179,128
adb shell sm list-volumes all            # public:179,129 mounted CF10-5918
adb pull /storage/CF10-5918/ sdcard_backup/   # СНАЧАЛА бэкап, карта будет стёрта
adb shell sm set-force-adoptable true
adb shell sm partition disk:179,128 private   # ~16 с на карте 4 ГБ
adb shell sm list-volumes all            # -> private:179,130 mounted <UUID>
```
UUID на этом телефоне: `cccd68b8-f441-42a5-824e-0e00a0d9090c`. В скрипте его брать из
`sm list-volumes all`: строка `private:<id> mounted <uuid>`, у которой третье поле не `null`.

### 6. Перенос данных на карту
```sh
U=<uuid>
adb shell pm move-primary-storage $U                       # фото/музыка/загрузки -> карта
adb shell pm move-package io.github.keycalc $U             # сторонние приложения по одному
adb shell settings put global default_install_location 2   # новые приложения -> карта
adb shell pm get-install-location                          # -> 2[external]
adb shell pm path io.github.keycalc                        # -> /mnt/expand/<uuid>/app/...
```
Лаунчер (`io.github.keylauncher`) **намеренно не переносился**: если карта не смонтируется, не будет главного экрана.
Системные приложения (`/system/...`) перенести нельзя.

### 7. Проверки после всех изменений
```sh
adb shell pm list packages | grep -cE "dialer|mms$|contacts$|sspanak.tt9|systemui|phone$"   # всё на месте
adb shell settings get secure default_input_method   # io.github.sspanak.tt9/.ime.TraditionalT9
adb shell settings get global mouse_support_list   # прошивка дописывает туда обновлённые пакеты; move-package тоже обновление
adb shell dumpsys meminfo | grep -E "Total RAM|Free RAM"
adb shell df | grep -E "emulated|expand"
```

## Удалённые пакеты по категориям

| Категория | Пакеты |
|---|---|
| Калькулятор (заменён KeyCalc) | `com.sprd.sprdcalculator` |
| OTA / сбор данных | `com.adups.fota`, `com.adups.fota.sysoper` |
| Инженерные утилиты MTK | `com.mediatek.engineermode`, `com.mediatek.mtklogger`, `com.mediatek.ygps`, `com.mediatek.lbs.em2.ui`, `com.mediatek.bluetooth.dtt`, `com.mediatek.configurecheck`, `com.mediatek.atci.service`, `com.mtk.telephony`, `com.mediatek.miravision.ui`, `com.mediatek.sysinfo` |
| Заводские тесты | `com.nbbsw.factory_test`, `com.nbbsw.mmi_test`, `com.nbbird.hardwareinfo`, `com.nbbsw.compatiblemark`, `com.android.writeimei` |
| Китайские операторские / CDMA | `com.mediatek.deviceregister`, `com.tihomobi.sms.indication`, `com.android.utk`, `com.via.bypass`, `com.mediatek.omacp` |
| Бесполезное на кнопочном телефоне | `com.android.exchange`, `com.android.printspooler`, `com.android.bluetoothmidiservice`, `com.android.managedprovisioning`, `com.android.wallpapercropper`, `com.svox.pico`, `com.mediatek.datatransfer`, `com.mediatek.calendarimporter`, `com.android.statementservice` |
| Удалён раньше, отдельно | `com.qiku.android.launcher2` (стоковый лаунчер, заменён KeyLauncher) |
| Файловый менеджер (заменён KeyFiles, 2026-12-01) | `com.mediatek.filemanager`: в `backup/` лежат и APK, и `.odex` (в APK нет dex). По явному имени его никто не вызывает: в odex системных APK строка `mediatek.filemanager` есть только у EngineerMode |
| Клавиатура Nikie (заменена TT9, 2026-12-03) | `com.coooie.ime.t9ime`: в `backup/2026-12-03_190018/` APK (odex нет, приложение не одексировано). Шлёт набранные слова на `s.coooie.com:9092/cloudfontapp/t9`, SDK Umeng/Taobao (`odex/Nikie.txt`) |
| Музыка (заменена KeyMusic, 2026-12-01) | `com.android.music`: в `backup/` APK и `.odex`. Проверено dexdump-ом по всем системным odex: FMRadio открывает записи цепочкой Google Music → `com.android.music` → неявный `VIEW vnd.android.cursor.dir/playlist`, всё в `catch ActivityNotFoundException` (теперь открывается KeyMusic); SystemUI, MediaProvider, Bluetooth AVRCP только сравнивают имя пакета; `musicservicecommand` — broadcast, его слушает KeyMusic. Явно зовёт стоковый плеер только MTK DataProtection (не используется). MusicFX оставлен |

## Контакты и Телефон (исследование 2026-12-02)

Разбор odex через `skill/scripts/odex-dump.sh` (результаты в `debloat/odex/`).

- **Экран разговора.** `InCallController.bindToServices` в Telecom: InCallService с `BIND_INCALL_SERVICE` и
  meta-data `android.telecom.IN_CALL_SERVICE_UI` привязывается, если пакет — **default dialer** (`DefaultDialerManager`),
  `CONTROL_INCALL_EXPERIENCE` не требуется (лог `Found default-dialer's In-Call UI`). Значит, свой экран разговора возможен.
  Но: при **экстренном вызове** («Skipping default-dialer because of emergency call») и при ошибке привязки
  Telecom берёт системный InCallUI `com.android.dialer/com.android.incallui.InCallServiceImpl`.
  ⇒ **`com.android.dialer` не удалять**: без него у 112 и при сбое своего приложения не будет экрана разговора.
  Иконку можно скрыть в KeyLauncher.
- Default dialer назначается `adb shell telecom set-default-dialer <pkg>` (`telecom get-default-dialer`),
  настройка `secure dialer_default_application` (было `null` = системный).
- Красная кнопка = `ENDCALL` (скан-коды 107/62). Во время разговора её обрабатывает PhoneWindowManager (сброс),
  вне разговора — «домой». Зелёная = `CALL`.
- **Кто зовёт `com.android.contacts` по явному имени:** только `com.bird.dialer.speeddial.SpeedDialActivity` (быстрый набор
  стоковой звонилки, `GET_CONTENT phone_v2` → `ContactSelectionActivity`), SystemUI `VoiceWakeupManager` (голосовое
  пробуждение, не используется), OneTimeInitializer (миграция ярлыков). Bluetooth, Mms, TeleService, Dialer
  в остальном используют только провайдер (`authority com.android.contacts`).
- **MMS выбирает контакты MTK-экшенами** (неявно):
  `android.intent.action.contacts.list.PICKMULTIPHONEANDEMAILS` + type `vnd.android.cursor.dir/phone_v2` → результат
  `long[]` id строк Data в extra `com.mediatek.contacts.list.pickdataresult`;
  `android.intent.action.contacts.list.PICKMULTICONTACTS` + `vnd.android.cursor.dir/contact` (вложить vCard) →
  `long[]` id контактов в `com.mediatek.contacts.list.pickcontactsresult`.
- **SIM-контакты** в провайдер импортирует сам стоковый Contacts (`com.mediatek.contacts.simcontact.BootCmpReceiver`,
  аккаунты `SIM Account`/`USIM Account`). Без стока SIM-контакты в провайдер не попадут: KeyContacts читает их
  напрямую из `content://icc/adn`. Локальные контакты стока — аккаунт `Local Phone Account` / `Phone`.
- На 2026-12-02 SIM-карт в телефоне нет (`gsm.sim.state ABSENT,ABSENT`, слотов два), контактов 0.
- **Решение.** Поставлены KeyContacts и KeyPhone; KeyPhone — звонилка по умолчанию (было `null`). `com.android.dialer` оставлен
  навсегда (экран 112). `com.android.contacts` можно удалить после проверки KeyContacts в работе (MMS-выбор, «сохранить номер»):
  явно его зовёт только быстрый набор стоковой звонилки, которым больше не пользуемся. Перед удалением — `adb pull` APK и odex
  в `backup/`. Провайдер `com.android.providers.contacts` (контакты и журнал) не трогать.

### Стоковые «Сообщения» `com.android.mms` (MtkMms) — 2026-12-02

Проверялось, можно ли удалить их после установки KeySMS. Разбор `boot.oat`, odex SystemUI/Settings/Dialer/TelephonyProvider/
MmsService/MediaProvider и `dumpsys package com.android.mms`. **Вывод: не удалять, значок скрыт в KeyLauncher.**

Только сток делает (у других пакетов приёмников нет, KeySMS их не заменяет):
- **Сотовое вещание** `SMS_CB_RECEIVED` → `com.mediatek.cb.cbmsg.CBMessageReceiver` (экстренные оповещения; настройки каналов
  в `com.mediatek.cb.cbsettings.CellBroadcastSettings`). `com.android.cellbroadcastreceiver` в прошивке нет.
- **OMACP** (настройки оператора по SMS) — `com.mediatek.omacp.OMACPReceiver` внутри Mms (отдельный `com.mediatek.omacp` удалён раньше).
- Индикатор голосовой почты LTE (`com.mediatek.mwi.MwiReceiver`), SMS на SIM-карте (`ManageSimMessages`, `SimFullReceiver`).
- `framework-res` `default_sms_application` = `com.android.mms`: запасной вариант, если основное SMS-приложение пропадёт.

Упоминания по имени, которые замене не мешают:
- `com.bird.smartwake.SmartWakeCharSet.init` (boot.oat) — жест пробуждения открывает `com.android.mms.ui.BootActivity`, не используется.
- `MmsSmsProvider.broadcastUnreadMessageNumber` — бейдж непрочитанных `com.mediatek.action.UNREAD_CHANGED` для лаунчера.
- `SmsUsageMonitor.check` — сток освобождён от лимита частоты отправки (30 SMS за 30 мин); остальных он касается только при рассылке.
- `TaskStackBuilder.getIntents` — флаги задачи для процесса `com.android.mms`.
- MmsService `DownloadRequest.persistIfRequired` сохраняет скачанные MMS сам **только для `com.android.mms`**: другое SMS-приложение
  должно разбирать и сохранять MMS само (KeySMS MMS не поддерживает).
- SystemUI и Settings слушают `com.android.mms.transaction.START/STOP` (передача данных во время MMS).

SMS по умолчанию: `settings put secure sms_default_application <pkg>` + `appops set <pkg> WRITE_SMS allow` (было `com.android.mms`).
Пакет попадает в список подходящих, только если у него есть все 4 компонента: `SMS_DELIVER` (+`BROADCAST_SMS`),
`WAP_PUSH_DELIVER` (+`BROADCAST_WAP_PUSH`), активити `SENDTO smsto:` и сервис `RESPOND_VIA_MESSAGE` (+`SEND_RESPOND_VIA_MESSAGE`).

## T9-клавиатура и калькулятор `com.sprd` (2026-12-02)

После удаления стокового калькулятора `com.sprd.sprdcalculator` системная T9-клавиатура Nikie (`com.coooie.ime.t9ime`) на каждое
нажатие показывает «**Nikie soft envirnment error 2. Please contact iekie company!**» (в logcat `lq T9 : noPN:0`).
Разбор `odex/Nikie.txt`: `T9IME.onStartInput` → `j.h.a(Context)` проверяет, что установлен пакет с именем на префикс из
`b.d.E = {"com.sprd"}`. Флаг `b.d.F = false`, поэтому системным он быть не обязан. Код 1 — проверка свойств (`b.d.G = false`, выключена).

Решение: пустышка **`com.sprd.t9env`** (`apps/t9support`, `apk/T9Support.apk`, 8 КБ, `hasCode=false`, без активити и значка).
Деблоатер ставит её вместе с Key* и удаляет калькулятор, только если она уже стоит. Без пустышки калькулятор удалять нельзя.
После замены Nikie на TT9 пустышка больше не нужна, но не мешает (8 КБ, без кода): оставлена, чтобы Nikie можно было вернуть.

## Клавиатура Traditional T9 вместо Nikie (2026-12-03)

Nikie отправляет набранное открытым HTTP (тема 4PDA, `ct07-stock-viruses-4pda.md`; подтверждено строками в `odex/Nikie.txt`).
Замена — **Traditional T9** (`io.github.sspanak.tt9`, открытый код, github.com/sspanak/tt9), `apk/TT9.apk`:
- **Версия v60.0** — последняя с Android 5–6 (с v61 `minSdk 24`). Сборка **full** (204 МБ, словари в APK). У lite (2,9 МБ)
  словари качаются с `raw.githubusercontent.com` (Let's Encrypt, корень ISRG Root X1), а в прошивке из Let's Encrypt
  только просроченный DST Root CA X3: загрузка падает. Пользовательский сертификат не поможет — targetSdk 36 им не доверяет.
- После установки прошивка дописывает TT9 в `mouse_support_list` — деблоатер его оттуда убирает.
- Назначение: `ime enable` + `ime set io.github.sspanak.tt9/.ime.TraditionalT9` (делает деблоатер, шаг «Клавиатура»).
  Nikie удаляется шагом debloat, только если TT9 уже клавиатура по умолчанию.
- **Русский включается вручную:** значок TT9 → Languages → Languages → Русский (OK) → назад → Load Selected.
  Русский словарь (1,4 млн слов) грузится ~4 мин, английский ~1 мин. Занято ~400 МБ памяти телефона (APK + база словарей).
- Клавиши в поле ввода: `#` — режим (Предиктивный → 123 → abc), **долгое `#` — язык**, ←/→ — выбор подсказки,
  OK — принять слово (второе OK доходит до приложения: «готово»), правая софт-клавиша — стереть.
- Проверено в KeyFiles (новая папка с русским именем): ввод, выбор подсказки, подтверждение, после закрытия поля
  клавиатура не перехватывает D-pad (`mInputShown=false`).
- Откат: `adb shell ime set com.coooie.ime.t9ime/.T9IME` работает, только пока Nikie не удалена; после удаления —
  сброс к заводским настройкам (APK остаётся в /system); `adb install` APK из `backup/` не проверялся.

## Нельзя трогать

Звонки и телефония: `com.android.phone`, `com.android.dialer`, `com.android.server.telecom`, `com.android.mms`,
`com.android.mms.service`, `com.android.stk`, `com.mediatek.ims`, `com.mediatek.gba`, `com.mediatek.wfo.impl`,
`com.android.carrierconfig`, все `com.android.providers.*`.
Система: `android`, `com.mediatek`, `com.android.systemui`, `com.android.settings`, `com.android.shell`,
`com.android.defcontainer`, `com.android.packageinstaller`, `com.android.externalstorage`, `com.android.documentsui`,
`com.mediatek.fwk.plugin`, `com.mediatek.security`, `com.mediatek.dataprotection`, `com.mediatek.providers.drm`,
`com.android.inputdevices`, `com.android.keychain`, `com.android.location.fused`, `com.android.provision`,
`com.android.onetimeinitializer`, `com.android.webview`, `com.android.captiveportallogin`.
Ввод: текущая клавиатура по умолчанию (`settings get secure default_input_method`) — без неё нельзя набирать текст.
Полезные приложения (оставлены): камера, MusicFX, FM-радио, диктофон, часы, фонарик,
браузер, календарь, Bluetooth, `com.mediatek.schpwronoff`, `com.mediatek.batterywarning`.

## Грабли (обязательно учесть в скрипте)

1. **`adb shell` внутри `while read` съедает stdin.** Без `-n` и `</dev/null` цикл обработал только первую строку, остальные
   ушли в stdin adb. Всегда пиши `adb shell -n ... </dev/null`.
2. **В zsh переменная `path` связана с `PATH`.** `path=$(...)` ломает поиск команд (`command not found: sed`). Не называй переменные `path`.
3. **Старый adb возвращает код 0 даже при `Failure`.** Успех проверяй по тексту `Success` в выводе, а не по `$?`.
4. **`pm set-install-location 2` из shell запрещён** (`SecurityException: Package android does not belong to 2000`).
   Работает `settings put global default_install_location 2`, это та же настройка.
5. **`pm disable-user` и `pm hide` для системных пакетов запрещены.** Остаётся только `pm uninstall -k --user 0`.
6. **Откатить удаление почти нельзя:** `pm install-existing` на API 23 нет. Гарантированно возвращает только сброс к заводским.
   Можно попробовать `adb install -r backup/<pkg>.apk`, но это **не проверялось**.
7. `sm partition` идёт ~16 с и ничего не выводит. Ждать, потом проверять `sm list-volumes all`.
8. На старой карте были файлы `FSCK*.REC` (после повреждения ФС). Скрипт должен предупреждать: такая карта ненадёжна для adoptable.
9. Красная кнопка = HOME, при блокировке экрана нажатия уходят в keyguard. Для этих команд не важно, но вслепую клавиши не слать.

## Скрипт `ct07-debloat.sh`

Повторяет всё описанное выше на любом CT07 (новом, после сброса или уже обработанном). Повторный запуск безопасен:
уже сделанное пропускается. **Источник правды для списков — сам скрипт** (`JUNK`, `REPLACED`, `PROTECTED`), `remove_list.txt` — журнал.

```sh
debloat/ct07-debloat.sh                    # dry-run: план для подключённого телефона, ничего не меняет
debloat/ct07-debloat.sh --apply            # всё по порядку: install → debloat → adopt-sd
debloat/ct07-debloat.sh --apply --install  # только приложения Key*
debloat/ct07-debloat.sh --apply --debloat [--remove-contacts]
debloat/ct07-debloat.sh --apply --adopt-sd [--yes-wipe-sd]
```

1. **`--install`** — 11 APK из `apk/` (пропускает ту же версию, на телефоне новее — не трогает), `WRITE_SECURE_SETTINGS` и
   runtime-права как в `apps/*/install.sh`, DeviceAdmin лаунчера, KeyPhone — звонилка, KeySMS — SMS по умолчанию (старые значения
   печатаются в лог для отката), чистка `mouse_support_list` от `io.github.key*`. Предупреждает, если `apps/*/build/` новее `apk/`.
2. **`--debloat`** — 31 пакет мусора; заменённые стоковые (калькулятор, часы, галерея, диктофон, файлы, календарь, музыка) — только
   если стоит заменитель; стоковый лаунчер — последним и только если KeyLauncher стоит и объявляет HOME. `com.android.contacts` —
   только с `--remove-contacts`. Перед удалением APK и odex уходят в `backup/<дата>/`; без бэкапа пакет не удаляется.
   Пакеты из «Нельзя трогать» не удаляются никогда.
3. **`--adopt-sd`** — если карта уже private, только досматривает п. 6. Иначе: проверка `FSCK*.REC`, бэкап карты в
   `sdcard_backup/<дата>/`, подтверждение вводом `YES`, `sm set-force-adoptable true`, `sm partition <disk> private`, ожидание тома,
   `pm move-primary-storage`, `default_install_location 2`. Приложения Key* на карту **не переносит** (решение 2026-12-02):
   переносить вручную — Настройки → Приложения → Хранилище → Изменить или `pm move-package <pkg> <uuid>`.

**Цвет всех приложений** — перед установкой скрипт показывает меню с образцами цветов (↑/↓ и Enter, цифра 1–8 — сразу,
Esc — не менять); без вопроса — `--color 1–8|имя`. Записывается в
`settings global keyapps_accent` (индекс палитры 0–7) **до** установки. Каждое приложение берёт его как цвет по умолчанию
(`ThemeColors.defaultSeed`), пока цвет не выбран в самом приложении: свой выбор (и любое сохранение настроек приложения, которое
пишет `seed`) имеет приоритет. Сбросить на «свой у каждого»: `adb shell settings delete global keyapps_accent`.

**Перезагрузка** в конце каждого `--apply` (ждёт `sys.boot_completed`, потом проверки); отключить — `--no-reboot`.

Лог каждого `--apply` — `logs/<дата-время>.log`. Код выхода 1, если были ошибки.

### Windows: `ct07-debloat.ps1` + `ct07-debloat.bat`

Та же логика на PowerShell (Windows PowerShell 5.1 из Windows 10/11 или PowerShell 7). `.bat` запускает `.ps1` в обход
запрета на выполнение скриптов; двойной щелчок по нему показывает план и не закрывает окно. Параметры — в стиле PowerShell:

```bat
ct07-debloat.bat                          :: план
ct07-debloat.bat -Apply                   :: всё + меню цвета + перезагрузка
ct07-debloat.bat -Apply -Install -Color red
ct07-debloat.bat -Apply -Debloat -RemoveContacts
ct07-debloat.bat -Apply -AdoptSd -YesWipeSd -NoReboot
```

- Что копировать на компьютер с Windows: папку `apk\` и рядом папку `debloat\` с `ct07-debloat.ps1` и `ct07-debloat.bat`.
  Скрипт ищет APK в `..\apk` относительно себя. Бэкапы и логи пишутся в `debloat\`.
- adb: из `PATH`, из `platform-tools\` рядом со скриптом (или рядом с `apk\`) либо из Android SDK (`%LOCALAPPDATA%\Android\Sdk`).
- Без Android SDK нет `aapt2`, поэтому версии не сравниваются и приложения всегда переустанавливаются (`install -r`, это безопасно).
  Проверку «KeyLauncher объявляет HOME» без aapt2 скрипт пропускает.
- Меню цвета: ↑/↓ и Enter. Образцы показываются 24-битным цветом, если консоль это умеет (Windows Terminal), иначе ближайшим из 16 цветов консоли.
- `.ps1` сохранён в UTF-8 **с BOM**, а `.bat` в ASCII с CRLF. Без BOM PowerShell 5.1 прочитает кириллицу как ANSI.
  Если правите `.ps1` на Mac, сохраняйте BOM.
- ⚠️ На 2026-12-02 Windows-версия не запускалась ни разу: на Mac нет PowerShell. Первый запуск — без `-Apply`.
