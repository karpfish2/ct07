# Почему не получилось сделать своё FM-радио для CT07

Дата: 2026-11-30. Прошивка `F1_S1_180716`, Android 6.0 (API 23), MT6737M.

## Что хотели

Своё приложение-радио в стиле Material You, с регулировкой громкости прямо в приложении,
а стоковое `com.android.fmradio` удалить.

## Итог

Обычное (установленное через adb) приложение **не может работать с FM-приёмником** на этом телефоне.
FM умеет включать только стоковое `FMRadio`. Если его удалить, FM на телефоне пропадёт совсем.
Поэтому задачу отменили, стоковое радио не трогали.

## Как устроено FM на CT07

| Что | Где / значение |
|---|---|
| Стоковое приложение | `/system/priv-app/FMRadio/FMRadio.apk`, пакет `com.android.fmradio`, версия 2.0 (AOSP/MediaTek), флаг `PRIVILEGED` |
| Нативная библиотека | `/system/lib/libfmjni.so` (+ `libfmcust.so`), регистрирует JNI для класса `com/android/fmradio/FmNative`, открывает `/dev/fm` |
| Устройство чипа | `/dev/fm`, права `0660 media:media` (из `/ueventd.mt6735.rc`) |
| SELinux | `Enforcing`, тип устройства `fm_device` |

## Почему своё приложение не может

1. **Доступ к `/dev/fm` только у группы `media`.** Сторонние приложения получают обычный uid (10xxx)
   без этой группы, поэтому открыть устройство не могут.

2. **Группу `media` даёт только системное право.** В `/system/etc/permissions/platform.xml`:
   ```xml
   <permission name="android.permission.ACCESS_FM_RADIO">
       <group gid="media" />
   </permission>
   ```
   При этом у `ACCESS_FM_RADIO` уровень `signature|privileged` (`dumpsys package`). Получить его можно,
   только если приложение подписано ключом прошивки или лежит в `/system/priv-app`.
   `pm grant` такое право не выдаёт: он работает только для runtime- и development-разрешений.

3. **Звук FM тоже требует системных прав.** Чтобы вывести звук тюнера в динамик или наушники, нужны
   `MODIFY_AUDIO_ROUTING` (audio patch) или `CAPTURE_AUDIO_OUTPUT` (запись с источника FM-тюнера),
   у обоих уровень `signature|privileged`. Даже с доступом к чипу звука бы не было.

4. **Ключ прошивки закрытый.** `FMRadio.apk` и сам `android` подписаны одним сертификатом
   производителя:
   ```
   Owner: EMAILADDRESS=nbbsw@nbbsw.com, CN=Android, ...
   SHA1:  1C:08:AE:02:79:D8:40:81:8D:1F:D5:06:F5:E5:22:2F:09:1E:58:20
   ```
   Это не публичный тестовый ключ AOSP, поэтому нельзя подписать своё приложение «как системное»
   и поставить его обновлением поверх `com.android.fmradio`.

5. **Стоковым радио нельзя управлять со стороны.** В его манифесте `FmService` и `FmProvider`
   объявлены с `exported=false`. Открыты только окна (`FmMainActivity`, инженерное `FmEmActivity`)
   и ресивер медиакнопок, а через них частоту, поиск и громкость не задать. Поэтому не получится
   и вариант «своё окно поверх стокового движка».

6. **Записать своё приложение в `/system` нельзя.** Сборка `user` / `dev-keys`, `ro.secure=1`,
   `/system` смонтирован только для чтения, root нет.

## Что можно сделать вместо этого

- **Интернет-радио.** Своё приложение (KeyRadio) на фреймворке без AndroidX: онлайн-потоки через
  `MediaPlayer`, громкость `STREAM_MUSIC` прямо в интерфейсе, избранные станции, управление кнопками,
  палитра Material You из `ThemeColors`. Системные права не нужны. Стоковое FM при этом можно оставить
  или удалить, по желанию.
- **Оставить стоковое FM как есть.** Громкость в нём регулируется системными клавишами или из
  системной шторки.

## Как проверить самому (только чтение)

```sh
adb shell grep -i fm /ueventd.mt6735.rc                       # права /dev/fm
adb shell grep -B2 -A4 ACCESS_FM_RADIO /system/etc/permissions/platform.xml
adb shell dumpsys package | grep -A3 "Permission \[android.permission.ACCESS_FM_RADIO\]"
adb shell dumpsys package com.android.fmradio | grep -E "privateFlags|signatures"
```
