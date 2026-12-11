# Ctyon CT07 — приложения, деблоатер и очистка прошивки

Кнопочный смартфон **Ctyon CT07**: Android 6.0 (API 23), MT6737M, 512 МБ ОЗУ,
экран 240×320 ldpi (120 dpi), **без сенсора** — только D-pad, OK, две софт-клавиши,
зелёная/красная и цифры. Прошивка `F1_S1_180716`.

Это главный репозиторий проекта: здесь лежат деблоатер, готовые APK и ссылки на
отдельные репозитории приложений. Каждое приложение — самостоятельный репозиторий
со своим исходным кодом, `build.sh` и `install.sh`.

## Репозитории приложений

| Приложение | Что делает | Репозиторий |
|---|---|---|
| **KeyLauncher** | главный экран, сетка 2×2/3×3, Material You, блокировка красной кнопкой | [ct07-keylauncher](https://github.com/karpfish2/ct07-keylauncher) |
| **KeyCalc** | калькулятор с историей и вторым слоем клавиш | [ct07-keycalc](https://github.com/karpfish2/ct07-keycalc) |
| **KeyClock** | часы, будильник, таймер, секундомер | [ct07-keyclock](https://github.com/karpfish2/ct07-keyclock) |
| **KeyGallery** | галерея, видеоплеер, обрезка фото | [ct07-keygallery](https://github.com/karpfish2/ct07-keygallery) |
| **KeyCamera** | камера: фото, видео, вспышка, таймер, эффекты | [ct07-keycamera](https://github.com/karpfish2/ct07-keycamera) |
| **KeyPhoto** | фоторедактор: яркость, контраст, 9 фильтров, поворот, отражение, обрезка | [ct07-keyphoto](https://github.com/karpfish2/ct07-keyphoto) |
| **KeyRecorder** | диктофон с фоновой записью | [ct07-keyrecorder](https://github.com/karpfish2/ct07-keyrecorder) |
| **KeyFiles** | файловый менеджер, выбор файлов, просмотр текста | [ct07-keyfiles](https://github.com/karpfish2/ct07-keyfiles) |
| **KeyCalendar** | календарь с событиями и напоминаниями | [ct07-keycalendar](https://github.com/karpfish2/ct07-keycalendar) |
| **KeyMusic** | музыкальный плеер, плейлисты, фон и MediaSession | [ct07-keymusic](https://github.com/karpfish2/ct07-keymusic) |
| **KeyContacts** | контакты, поиск T9, SIM, vCard | [ct07-keycontacts](https://github.com/karpfish2/ct07-keycontacts) |
| **KeyPhone** | журнал, набор, свой экран разговора | [ct07-keyphone](https://github.com/karpfish2/ct07-keyphone) |
| **KeySMS** | SMS-клиент с T9 и двумя SIM | [ct07-keysms](https://github.com/karpfish2/ct07-keysms) |
| **KeySnake** | ретро-змейка в стиле ЖК-экрана | [ct07-keysnake](https://github.com/karpfish2/ct07-keysnake) |
| **KeyBlocks** | тетрис: стакан 10×20, 7 фигур, запас, уровни | [ct07-keyblocks](https://github.com/karpfish2/ct07-keyblocks) |
| **Key2048** | классическая 2048: сохранение партии, рекорд и отмена ходов | [ct07-key2048](https://github.com/karpfish2/ct07-key2048) |
| **KeyGames** | сборник пяти игр: 2048, «Блоки», «Змейка», Google Dino и Flappy Bird | [ct07-keygames](https://github.com/karpfish2/ct07-keygames) |
| **KeyTorch** | фонарик, стробоскоп, SOS и азбука Морзе | [ct07-keytorch](https://github.com/karpfish2/ct07-keytorch) |
| **KeyMagisk** | управление Magisk с кнопок: root, модули, DenyList, журнал | [ct07-keymagisk](https://github.com/karpfish2/ct07-keymagisk) |
| **KeyLock** | экран блокировки под кнопки: часы, счётчики, «Сейчас играет», разблокировка удержанием `*` | [ct07-keylock](https://github.com/karpfish2/ct07-keylock) |
| **T9Support** | пустышка `com.sprd.t9env` для совместимости с T9 | [ct07-t9support](https://github.com/karpfish2/ct07-t9support) |
| **KeyBrowser** | браузер на системном WebView с управлением кнопками | [ct07-keybrowser](https://github.com/karpfish2/ct07-keybrowser) |
| **KeyGram** | клиент Telegram на TDLib | [ct07-keygram](https://github.com/karpfish2/ct07-keygram) |
| **KeyVPN** | VPN-клиент на Xray с TUN | [ct07-keyvpn](https://github.com/karpfish2/ct07-keyvpn) |
| **KeyDeepSeek** | клиент DeepSeek API: чат, модели, фото с камеры, ключ по QR, свой endpoint | [ct07-keydeepseek](https://github.com/karpfish2/ct07-keydeepseek) |

## LineageOS 14.1

[ct07-lineage](https://github.com/karpfish2/ct07-lineage) — сборка LineageOS 14.1 (Android 7.1.2)
для CT07: в систему вшиты Key-приложения и TT9, в boot — Magisk и патч ядра,
после которого фонарик работает сразу. Готовый zip:
[релиз v1.5](https://github.com/karpfish2/ct07-lineage/releases/tag/v1.5).
В нём 17 Key-приложений, включая KeyLock — свой экран блокировки под кнопки с карточкой
«Сейчас играет» — и KeyGames, сборник игр 2048, Блоки, Змейка, Дино и Flappy Bird.
С v1.5 обновлены KeyTorch, KeyGallery, KeyLock и KeyRecorder — исправлены Critical, найденные аудитом.
С v1.3 — свои splash и бут-анимация (клавиатура 3×3 с бегущей подсветкой и надписью
«CT07 Key») и ASCII-баннер в установщике.

## Скриншоты

Сняты на самом CT07 (240×320). У T9Support нет интерфейса.

<table>
<tr>
<td align="center"><img src="docs/screenshots/keylauncher.png" width="160"><br><b>KeyLauncher</b></td>
<td align="center"><img src="docs/screenshots/keycalc.png" width="160"><br><b>KeyCalc</b></td>
<td align="center"><img src="docs/screenshots/keyclock.png" width="160"><br><b>KeyClock</b></td>
<td align="center"><img src="docs/screenshots/keygallery.png" width="160"><br><b>KeyGallery</b></td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/keyrecorder.png" width="160"><br><b>KeyRecorder</b></td>
<td align="center"><img src="docs/screenshots/keyfiles.png" width="160"><br><b>KeyFiles</b></td>
<td align="center"><img src="docs/screenshots/keycalendar.png" width="160"><br><b>KeyCalendar</b></td>
<td align="center"><img src="docs/screenshots/keymusic.png" width="160"><br><b>KeyMusic</b></td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/keycontacts.png" width="160"><br><b>KeyContacts</b></td>
<td align="center"><img src="docs/screenshots/keyphone.png" width="160"><br><b>KeyPhone</b></td>
<td align="center"><img src="docs/screenshots/keysms.png" width="160"><br><b>KeySMS</b></td>
<td align="center"><img src="docs/screenshots/keysnake.png" width="160"><br><b>KeySnake</b></td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/keytorch.png" width="160"><br><b>KeyTorch</b></td>
<td align="center"><img src="docs/screenshots/keymagisk.png" width="160"><br><b>KeyMagisk</b></td>
<td align="center"><img src="docs/screenshots/keybrowser.png" width="160"><br><b>KeyBrowser</b></td>
<td align="center"><img src="docs/screenshots/keygram.png" width="160"><br><b>KeyGram</b></td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/keyvpn.png" width="160"><br><b>KeyVPN</b></td>
<td align="center"><img src="docs/screenshots/keyblocks.png" width="160"><br><b>KeyBlocks</b></td>
<td align="center"><img src="docs/screenshots/keylock.png" width="160"><br><b>KeyLock</b></td>
<td align="center"><img src="docs/screenshots/key2048.png" width="160"><br><b>Key2048</b></td>
</tr>
<tr>
<td align="center"><img src="docs/screenshots/keygames.png" width="160"><br><b>KeyGames</b></td>
<td align="center"><img src="docs/screenshots/keyphoto.png" width="160"><br><b>KeyPhoto</b></td>
<td align="center"><img src="docs/screenshots/keydeepseek.png" width="160"><br><b>KeyDeepSeek</b></td>
<td></td>
</tr>
</table>

## Что в этом репозитории

| Путь | Что это |
|---|---|
| `debloat/ct07-debloat.sh` | **Деблоатер**: ставит основные Key* из `apk/`, удаляет стоковый мусор, включает adoptable SD |
| `debloat/ct07-debloat.ps1`, `.bat` | То же для Windows (PowerShell); на Windows не проверялось |
| `debloat/README.md` | Журнал debloat: что и почему удаляется, как откатить |
| `debloat/FM_RADIO.md` | Почему своё FM-радио сделать нельзя |
| `apk/` | Готовые APK Key* и T9Support (TT9 скачивается отдельно, см. `apk/README.md`) |
| [Releases](https://github.com/karpfish2/ct07/releases) | [Общий релиз v1.7](https://github.com/karpfish2/ct07/releases/tag/v1.7) со всеми APK сразу |
| `scripts/build.sh` | Сборка APK без Gradle: aapt2 → javac → d8 → zipalign → apksigner |
| `scripts/ct07-install.sh` | Установка APK на CT07 с обходом «режима мыши» |
| `scripts/fetch-tt9.sh` | Скачать Traditional T9 v60.0 full в `apk/TT9.apk` |

Исходники приложений в этот репозиторий не входят — они в отдельных репозиториях
из таблицы выше. Так каждое приложение можно собирать и обновлять независимо.

## Деблоатер

По умолчанию скрипт только показывает план, ничего не меняя:

```sh
./debloat/ct07-debloat.sh
```

Выполнить всё (установка приложений → debloat → перенос на SD → перезагрузка):

```sh
./debloat/ct07-debloat.sh --apply
```

Полезные варианты:

```sh
./debloat/ct07-debloat.sh --apply --install          # только установить приложения
./debloat/ct07-debloat.sh --apply --debloat          # только удалить стоковое
./debloat/ct07-debloat.sh --apply --adopt-sd         # только SD-карта как внутренняя
./debloat/ct07-debloat.sh --apply --color red        # цвет всех Key* без вопроса
./debloat/ct07-debloat.sh --apply --no-reboot        # без перезагрузки
```

Требования: `adb` в `PATH`, подключённый CT07 с включённой отладкой по USB,
Android SDK (aapt2). Перед удалением каждого пакета скрипт выгружает его APK и odex
в `debloat/backup/<дата>/`; удаление системных приложений необратимо без сброса.

Для замены клавиатуры положите `TT9.apk` в `apk/`:

```sh
./scripts/fetch-tt9.sh
```

`KeyBrowser`, `KeyGram` и `KeyVPN` в деблоатер не входят: это крупные
необязательные приложения. Их удобнее ставить из их репозиториев (`./install.sh`)
или вручную: `./scripts/ct07-install.sh apk/KeyBrowser.apk .BrowserActivity`.
`KeyCamera` тоже ставится отдельно — из её репозитория или релиза.

## Сборка приложений

Gradle не нужен. В каждом репозитории приложения:

```sh
./build.sh      # → build/app.apk (у KeyLauncher — build/KeyLauncher.apk)
./install.sh    # установка на подключённый CT07
```

Приложения написаны под API 23 без AndroidX и Kotlin, весь экран рисует один
кастомный View. Подпись — debug-ключ `~/.android/debug.keystore`; если его потерять,
обновить приложения поверх не получится.

## Удаление вирусов и закладок прошивки

Инструкция по очистке стока и Magisk-модуль **ct07-clean** — в отдельном
репозитории: [karpfish2/ct07-clean](https://github.com/karpfish2/ct07-clean).
Готовый модуль: [ct07-clean v2](https://github.com/karpfish2/ct07-clean/releases/tag/v2).

Там:
- `VIRUS-REMOVAL.md` — пошаговая инструкция: что удалить без root, как снять дамп,
  поставить Magisk v30.7, отключить компоненты закладок в Settings/SystemUI;
- `ct07-clean` — модуль: маскирует вредоносные APK, закрывает сеть для uid 1000
  и известные C2-адреса, выключает captive portal;
- `scan/ct07-malware-scan.sh` — сканер, который ничего не меняет на телефоне;
- документация по найденным закладкам.

## Что важно знать про CT07

1. **«Режим мыши»**: прошивка включает курсор вместо D-pad для каждого нового или
   обновлённого приложения и сама дописывает пакет в `mouse_support_list`. Лечится
   через `WRITE_SECURE_SETTINGS` и чистку списка; `install.sh` делает это при установке.
2. **Системные приложения** нельзя обратимо отключить: работает только
   `pm uninstall -k --user 0`, вернуть почти нельзя без сброса.
3. **Красная кнопка = HOME**. Блокировка экрана — через DeviceAdmin (`force-lock`).
4. **Экран блокировки** из adb не снимается; скриншоты при нём бесполезны.
5. **Память**: 512 МБ ОЗУ, поэтому приложения намеренно маленькие (30–60 КБ APK,
   без AndroidX), а тяжёлые вещи вроде TDLib и Xray — отдельные крупные проекты.

## Лицензии

Сторонние компоненты сохраняют свои лицензии: TDLib — BSL-1.0, quirc — ISC,
Xray-core — MPL-2.0. Собственный код проекта — без явной лицензии, если не указано иное.
