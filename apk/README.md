# Готовые APK

Собраны из соответствующих репозиториев приложений на 2026-12-10.
Основные приложения ставит деблоатер (`debloat/ct07-debloat.sh --apply --install`),
остальные — вручную:

```sh
./scripts/ct07-install.sh apk/KeyClock.apk .ClockActivity
```

| Файл | Пакет | Примечание |
|---|---|---|
| `KeyLauncher.apk` | `io.github.keylauncher` | главный экран; ставится последним |
| `KeyCalc.apk` | `io.github.keycalc` | |
| `KeyClock.apk` | `io.github.keyclock` | |
| `KeyGallery.apk` | `io.github.keygallery` | |
| `KeyCamera.apk` | `io.github.keycamera` | фото, видео, вспышка, таймер, эффекты |
| `KeyPhoto.apk` | `io.github.keyphoto` | фоторедактор: фильтры, поворот, отражение, обрезка; сохраняет в `Pictures/KeyPhoto` |
| `KeyRecorder.apk` | `io.github.keyrec` | |
| `KeyFiles.apk` | `io.github.keyfiles` | |
| `KeyCalendar.apk` | `io.github.keycal` | |
| `KeyMusic.apk` | `io.github.keymusic` | |
| `KeyContacts.apk` | `io.github.keycontacts` | |
| `KeyPhone.apk` | `io.github.keyphone` | назначается звонилкой по умолчанию |
| `KeySMS.apk` | `io.github.keysms` | назначается SMS-приложением по умолчанию |
| `KeySnake.apk` | `io.github.keysnake` | |
| `KeyBlocks.apk` | `io.github.keyblocks` | тетрис: 10×20, запас, уровни |
| `Key2048.apk` | `io.github.key2048` | классическая 2048: сохранение партии, рекорд, отмена ходов |
| `KeyGames.apk` | `io.github.keygames` | сборник: 2048, Блоки, Змейка, Дино, Flappy Bird |
| `KeyTorch.apk` | `io.github.keytorch` | фонарик, стробоскоп, SOS и азбука Морзе |
| `KeyMagisk.apk` | `io.github.keymagisk` | управление Magisk с кнопок, нужен root |
| `KeyLock.apk` | `io.github.keylock` | экран блокировки под кнопки, «Сейчас играет»; системное приложение, вшит в LineageOS |
| `T9Support.apk` | `com.sprd.t9env` | пустышка для T9-клавиатуры |
| `KeyBrowser.apk` | `io.github.keybrowser` | |
| `KeyGram.apk` | `io.github.keygram` | 10 МБ, обычный Telegram (внутри TDLib) |
| `KeyGram-Xray.apk` | `io.github.keygram` | 22 МБ, TDLib + встроенный Xray SOCKS5 (без TUN) и QR-настройка перед входом |
| `KeyVPN.apk` | `io.github.keyvpn` | 12 МБ, внутри Xray |
| `KeyDeepSeek.apk` | `io.github.keydeepseek` | клиент DeepSeek: чат, модели, фото с камеры, QR-ключ, свой endpoint |

**TT9.apk** (Traditional T9 v60.0 full, 214 МБ) в репозиторий не входит: GitHub
не принимает файлы больше 100 МБ. Скачайте его в эту папку:

```sh
./scripts/fetch-tt9.sh
```

Без `apk/TT9.apk` деблоатер не заменит стоковую клавиатуру Nikie, но остальное
сделает. `SHA256SUMS` — контрольные суммы приложенных APK.
