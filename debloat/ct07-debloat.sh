#!/bin/bash
# Деблоатер Ctyon CT07: ставит приложения Key* из apk/, удаляет стоковый мусор и заменённые
# стоковые приложения, включает adoptable storage (SD-карта как внутренняя память).
#
# По умолчанию только показывает план (dry-run). Изменения — только с --apply.
# Подробности, что и почему удаляется: debloat/README.md.
#
#   ct07-debloat.sh                  # план всех шагов для подключённого телефона
#   ct07-debloat.sh --apply          # выполнить всё: install → debloat → adopt-sd
#   ct07-debloat.sh --apply --install            # только приложения
#   ct07-debloat.sh --apply --debloat --remove-contacts
#   ct07-debloat.sh --apply --adopt-sd [--yes-wipe-sd]
#   ct07-debloat.sh --apply --color red   # цвет всех Key* без вопроса (номер 1–8 или имя)
#
# Цвета: 1 синий/blue 2 сирень/lilac 3 бирюза/teal 4 зелёный/green 5 янтарь/amber
#        6 оранжевый/orange 7 красный/red 8 роза/rose. Без --color при установке покажет меню (стрелки + Enter).
# После --apply телефон перезагружается (отключить: --no-reboot).
#
# Совместим с bash 3.2 (macOS): без ассоциативных массивов и mapfile.

# Без pipefail: `… | grep -q` закрывает пайп раньше, и с pipefail найденное считалось бы ошибкой.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APK_DIR="$ROOT/apk"
DEBLOAT_DIR="$ROOT/debloat"
STAMP="$(date +%Y-%m-%d_%H%M%S)"

# ---------------------------------------------------------------- аргументы
APPLY=0; DRY=0; DO_INSTALL=0; DO_DEBLOAT=0; DO_ADOPT=0; REMOVE_CONTACTS=0; YES_WIPE=0; REBOOT=1; COLOR=""
usage() { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }
while [ $# -gt 0 ]; do
    case "$1" in
        --apply) APPLY=1 ;;
        --dry-run) DRY=1 ;;
        --install) DO_INSTALL=1 ;;
        --debloat) DO_DEBLOAT=1 ;;
        --adopt-sd) DO_ADOPT=1 ;;
        --remove-contacts) REMOVE_CONTACTS=1 ;;
        --yes-wipe-sd) YES_WIPE=1 ;;
        --no-reboot) REBOOT=0 ;;
        --color) [ $# -ge 2 ] || { echo "--color: нужен цвет" >&2; usage 1; }; COLOR="$2"; shift ;;
        --color=*) COLOR="${1#--color=}" ;;
        -h|--help) usage 0 ;;
        *) echo "неизвестный аргумент: $1" >&2; usage 1 ;;
    esac
    shift
done
[ "$DRY" = 1 ] && APPLY=0
if [ "$DO_INSTALL$DO_DEBLOAT$DO_ADOPT" = "000" ]; then DO_INSTALL=1; DO_DEBLOAT=1; DO_ADOPT=1; fi

# ---------------------------------------------------------------- данные
# Приложения: APK|пакет|главная активити|каталог в apps/|runtime-права через пробел
APPS=(
"KeyLauncher|io.github.keylauncher|.LauncherActivity|launcher|"
"KeyCalc|io.github.keycalc|.CalcActivity|calc|"
"KeyClock|io.github.keyclock|.ClockActivity|clock|"
"KeyGallery|io.github.keygallery|.GalleryActivity|gallery|READ_EXTERNAL_STORAGE WRITE_EXTERNAL_STORAGE"
"KeyRecorder|io.github.keyrec|.RecorderActivity|recorder|RECORD_AUDIO READ_EXTERNAL_STORAGE WRITE_EXTERNAL_STORAGE"
"KeyFiles|io.github.keyfiles|.FilesActivity|files|READ_EXTERNAL_STORAGE WRITE_EXTERNAL_STORAGE"
"KeyCalendar|io.github.keycal|.CalendarActivity|calendar|READ_CALENDAR WRITE_CALENDAR"
"KeyMusic|io.github.keymusic|.MusicActivity|music|READ_EXTERNAL_STORAGE WRITE_EXTERNAL_STORAGE"
"KeyContacts|io.github.keycontacts|.ContactsActivity|contacts|READ_CONTACTS WRITE_CONTACTS CALL_PHONE READ_PHONE_STATE READ_EXTERNAL_STORAGE WRITE_EXTERNAL_STORAGE"
"KeyPhone|io.github.keyphone|.PhoneActivity|phone|CALL_PHONE READ_CALL_LOG WRITE_CALL_LOG READ_CONTACTS READ_PHONE_STATE"
"KeySMS|io.github.keysms|.SmsActivity|sms|READ_SMS SEND_SMS RECEIVE_SMS RECEIVE_MMS RECEIVE_WAP_PUSH READ_CONTACTS READ_PHONE_STATE CALL_PHONE"
"KeyGames|io.github.keygames|.GamesActivity|games|"
# Пустышка без кода: T9-клавиатура Nikie требует пакет «com.sprd*», иначе на каждое нажатие
# «Nikie soft envirnment error 2». Единственный такой стоковый пакет — калькулятор (apps/t9support).
"T9Support|com.sprd.t9env|-|t9support|-"
# Клавиатура Traditional T9 v60.0 full (последняя с Android 6; словари внутри APK: у lite загрузка словаря
# падает, в прошивке нет корня ISRG Root X1). Заменяет стоковую Nikie, которая шлёт набранное на s.coooie.com:9092.
"TT9|io.github.sspanak.tt9|-|-|-"
)
# Палитра — ThemeColors.SEEDS во всех приложениях (индекс 0–7). Общий цвет по умолчанию приложения
# читают из Settings.Global keyapps_accent (ThemeColors.defaultSeed), пока цвет не выбран в самом приложении.
COLOR_NAMES=(Синий Сирень Бирюза Зелёный Янтарь Оранжевый Красный Роза)
COLOR_RGB=(0B57D0 6750A4 006A6A 386A20 7D5700 B3541E B3261E 9C4146)
COLOR_KEY=keyapps_accent
LAUNCHER_PKG=io.github.keylauncher
DIALER_PKG=io.github.keyphone
SMS_PKG=io.github.keysms
IME_PKG=io.github.sspanak.tt9
IME_ID=io.github.sspanak.tt9/.ime.TraditionalT9

# Мусор: удаляется всегда (проверено на CT07 2026-11-30, все ответили Success).
JUNK=(
com.adups.fota com.adups.fota.sysoper
com.mediatek.mtklogger com.mediatek.engineermode com.mediatek.atci.service com.mediatek.configurecheck
com.mediatek.lbs.em2.ui com.mediatek.ygps com.mtk.telephony com.mediatek.bluetooth.dtt
com.mediatek.miravision.ui com.mediatek.sysinfo
com.nbbird.hardwareinfo com.nbbsw.compatiblemark com.nbbsw.factory_test com.nbbsw.mmi_test com.android.writeimei
com.mediatek.deviceregister com.tihomobi.sms.indication com.android.utk com.via.bypass com.mediatek.omacp
com.android.exchange com.android.printspooler com.android.bluetoothmidiservice com.android.managedprovisioning
com.android.wallpapercropper com.svox.pico com.mediatek.datatransfer com.mediatek.calendarimporter
com.android.statementservice
)
# Заменённые стоковые: стоковый|заменитель. Удаляются, только если заменитель установлен.
# Лаунчер — последним (см. remove_launcher).
REPLACED=(
"com.sprd.sprdcalculator|io.github.keycalc+com.sprd.t9env"
"com.android.deskclock|io.github.keyclock"
"com.android.gallery3d|io.github.keygallery"
"com.android.soundrecorder|io.github.keyrec"
"com.mediatek.filemanager|io.github.keyfiles"
"com.android.calendar|io.github.keycal"
"com.android.music|io.github.keymusic"
"com.coooie.ime.t9ime|io.github.sspanak.tt9"
)
CONTACTS_STOCK="com.android.contacts|io.github.keycontacts"
LAUNCHER_STOCK="com.qiku.android.launcher2|io.github.keylauncher"

# Нельзя удалять ни при каких условиях (debloat/README.md, «Нельзя трогать»).
PROTECTED=(
android com.mediatek
com.android.phone com.android.dialer com.android.server.telecom com.android.mms com.android.mms.service
com.android.stk com.mediatek.ims com.mediatek.gba com.mediatek.wfo.impl com.android.carrierconfig
com.android.systemui com.android.settings com.android.shell com.android.defcontainer com.android.packageinstaller
com.android.externalstorage com.android.documentsui com.mediatek.fwk.plugin com.mediatek.security
com.mediatek.dataprotection com.mediatek.providers.drm com.android.inputdevices com.android.keychain
com.android.location.fused com.android.provision com.android.onetimeinitializer com.android.webview
com.android.captiveportallogin
com.mediatek.camera com.android.musicfx com.android.fmradio com.topwise.flashlight com.android.browser
com.android.bluetooth com.mediatek.schpwronoff com.mediatek.batterywarning
)

# ---------------------------------------------------------------- вывод и отчёт
if [ "$APPLY" = 1 ]; then
    mkdir -p "$DEBLOAT_DIR/logs"
    LOG="$DEBLOAT_DIR/logs/$STAMP.log"
    exec > >(tee -a "$LOG") 2>&1
fi
R_DONE=(); R_SKIP=(); R_FAIL=()
done_()  { R_DONE+=("$*"); echo "  ✓ $*"; }
skip()   { R_SKIP+=("$*"); echo "  · $*"; }
fail()   { R_FAIL+=("$*"); echo "  ✗ $*"; }
plan()   { echo "  → [план] $*"; }
step()   { echo; echo "== $* =="; }
die()    { echo "ОШИБКА: $*" >&2; exit 1; }

# ---------------------------------------------------------------- adb
command -v adb >/dev/null || die "adb не найден в PATH"
SERIAL="${ANDROID_SERIAL:-}"
if [ -z "$SERIAL" ]; then
    SERIAL=$(adb devices | awk 'NR>1 && $2=="device" && $1 !~ /^emulator-/ {print $1; exit}')
fi
[ -n "$SERIAL" ] || die "телефон не подключён (adb devices пуст или не разрешена отладка)"
# Команда на телефоне: stdin закрыт (иначе adb съедает stdin циклов), \r убран.
sh_()  { adb -s "$SERIAL" shell -n "$@" </dev/null 2>&1 | tr -d '\r'; }
adb_() { adb -s "$SERIAL" "$@" </dev/null 2>&1 | tr -d '\r'; }

MODEL=$(sh_ getprop ro.product.model)
[ "$MODEL" = "CT07" ] || die "устройство $SERIAL — «$MODEL», а не CT07. Скрипт работает только с CT07."

installed() { sh_ pm list packages "$1" | grep -qx "package:$1"; }
is_protected() { local p; for p in "${PROTECTED[@]}"; do [ "$p" = "$1" ] && return 0; done; return 1; }
dev_version() { sh_ dumpsys package "$1" | sed -n 's/^ *versionCode=\([0-9]*\).*/\1/p' | head -1; }

AAPT2=""
SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
if [ -d "$SDK/build-tools" ]; then
    BT=$(ls "$SDK/build-tools" | sort -V | tail -1)
    [ -x "$SDK/build-tools/$BT/aapt2" ] && AAPT2="$SDK/build-tools/$BT/aapt2"
fi
apk_version() { [ -n "$AAPT2" ] && "$AAPT2" dump badging "$1" 2>/dev/null | sed -n "s/^package: .*versionCode='\([0-9]*\)'.*/\1/p"; }

echo "CT07 $SERIAL, прошивка $(sh_ getprop ro.build.display.id), Android $(sh_ getprop ro.build.version.release)"
if [ "$APPLY" = 1 ]; then echo "Режим: ВЫПОЛНЕНИЕ (лог: $LOG)"; else echo "Режим: dry-run, ничего не меняется (для выполнения добавьте --apply)"; fi
[ -z "$AAPT2" ] && echo "(aapt2 не найден: версии APK не сравниваются, приложения будут переустановлены)"

# ================================================================ 1. приложения
clean_mouse_list() {
    local cur new
    cur=$(sh_ settings get global mouse_support_list)
    new=$(printf '%s' "$cur" | tr ',' '\n' | grep -v -E '^(io\.github\.key|com\.sprd\.t9env$|io\.github\.sspanak\.tt9$)' | grep -v '^$' | tr '\n' ',')
    if [ "$cur" = "$new" ]; then skip "mouse_support_list: приложений Key* нет"; return; fi
    if [ "$APPLY" = 1 ]; then
        echo "  mouse_support_list было: $cur"
        sh_ settings put global mouse_support_list "'$new'" >/dev/null
        done_ "Key* убраны из mouse_support_list (режим мыши)"
    else
        plan "убрать Key* из mouse_support_list"
    fi
}

grant_perms() {  # pkg perms...
    local pkg="$1"; shift
    local out p
    out=$(sh_ pm grant "$pkg" android.permission.WRITE_SECURE_SETTINGS)
    [ -n "$out" ] && echo "    WRITE_SECURE_SETTINGS: $(echo "$out" | head -1)"
    for p in "$@"; do
        out=$(sh_ pm grant "$pkg" "android.permission.$p")
        [ -n "$out" ] && fail "$pkg: не выдано $p: $(echo "$out" | head -1)"
    done
}

# --color: номер 1–8, русское или латинское имя -> индекс 0–7 (пусто, если не распознано).
color_index() {
    case "$1" in
        1|синий|Синий|blue) echo 0 ;;       2|сирень|Сирень|lilac|purple) echo 1 ;;
        3|бирюза|Бирюза|teal) echo 2 ;;     4|зелёный|Зелёный|зеленый|Зеленый|green) echo 3 ;;
        5|янтарь|Янтарь|amber) echo 4 ;;    6|оранжевый|Оранжевый|orange) echo 5 ;;
        7|красный|Красный|red) echo 6 ;;    8|роза|Роза|rose|pink) echo 7 ;;
    esac
}

# Образец цвета для терминала: truecolor, если терминал его объявляет, иначе ближайший из 256 цветов.
swatch() {  # RRGGBB
    local r=$((16#${1:0:2})) g=$((16#${1:2:2})) b=$((16#${1:4:2}))
    case "${COLORTERM:-}" in
        truecolor|24bit) printf '\033[48;2;%d;%d;%dm      \033[0m' "$r" "$g" "$b" ;;
        *) printf '\033[48;5;%dm      \033[0m' $((16 + 36 * ((r * 5 + 127) / 255) + 6 * ((g * 5 + 127) / 255) + (b * 5 + 127) / 255)) ;;
    esac
}

# Меню выбора цвета стрелками. Рисуется прямо в /dev/tty (не в лог).
# Пункты 0–7 — цвета, 8 — «не менять». Результат в MENU_RESULT; 1 — отмена (Esc/q).
MENU_RESULT=""
color_menu() {  # начальный пункт
    local sel="$1" n=9 i key rest first=1
    printf '\033[?25l' >/dev/tty                       # спрятать курсор
    trap 'printf "\033[?25h" >/dev/tty' EXIT
    while :; do
        [ "$first" = 1 ] || printf '\033[%dA' $((n + 1)) >/dev/tty   # вернуться к началу меню
        first=0
        {
            printf '\r\033[K  ↑/↓ — выбрать, Enter — готово, 1–8 — сразу, Esc — не менять\n'
            for i in 0 1 2 3 4 5 6 7 8; do
                printf '\r\033[K'
                if [ "$i" = "$sel" ]; then printf '  \033[1m▶ '; else printf '    '; fi
                if [ "$i" -lt 8 ]; then swatch "${COLOR_RGB[$i]}"; printf ' %d  %s' $((i + 1)) "${COLOR_NAMES[$i]}"
                else printf '%6s    Не менять (у каждого приложения свой)' ''; fi
                printf '\033[0m\n'
            done
        } >/dev/tty
        IFS= read -rsn1 key </dev/tty || return 1
        case "$key" in
            $'\033')
                IFS= read -rsn2 -t 1 rest </dev/tty || rest=""
                case "$rest" in
                    '[A'|'OA') sel=$(( (sel + n - 1) % n )) ;;
                    '[B'|'OB') sel=$(( (sel + 1) % n )) ;;
                    '') MENU_RESULT=8; return 1 ;;      # одиночный Esc
                esac ;;
            k) sel=$(( (sel + n - 1) % n )) ;;
            j) sel=$(( (sel + 1) % n )) ;;
            [1-8]) MENU_RESULT=$((key - 1)); return 0 ;;
            q|Q) MENU_RESULT=8; return 1 ;;
            '') MENU_RESULT=$sel; return 0 ;;          # Enter
        esac
    done
}

choose_color() {
    echo "Цвет приложений"
    local cur idx
    cur=$(sh_ settings get global "$COLOR_KEY")
    case "$cur" in [0-7]) echo "  сейчас: ${COLOR_NAMES[$cur]}" ;; *) echo "  сейчас: свой у каждого приложения" ;; esac
    if [ -n "$COLOR" ]; then
        idx=$(color_index "$COLOR")
        [ -n "$idx" ] || die "--color $COLOR: неизвестный цвет (1–8 или имя, см. --help)"
    elif [ "$APPLY" = 1 ] && [ -t 0 ] && [ -r /dev/tty ]; then
        local start=8; case "$cur" in [0-7]) start=$cur ;; esac
        color_menu "$start"
        printf '\033[?25h' >/dev/tty; trap - EXIT
        idx="$MENU_RESULT"
        [ "$idx" = 8 ] && { skip "цвет приложений не меняется"; return; }
    else
        plan "с --apply покажет меню выбора цвета (или задайте --color 1–8)"; return
    fi
    if [ "$cur" = "$idx" ]; then skip "цвет уже ${COLOR_NAMES[$idx]}"; return; fi
    if [ "$APPLY" = 1 ]; then
        sh_ settings put global "$COLOR_KEY" "$idx" >/dev/null
        if [ "$(sh_ settings get global "$COLOR_KEY")" = "$idx" ]; then
            done_ "цвет всех приложений: ${COLOR_NAMES[$idx]} (где цвет уже выбран в самом приложении, останется свой)"
        else fail "не удалось записать $COLOR_KEY"; fi
    else
        plan "цвет всех приложений: ${COLOR_NAMES[$idx]} (settings put global $COLOR_KEY $idx)"
    fi
}

step_install() {
    step "1. Приложения Key* из apk/"
    # Цвет пишется ДО установки: свежее приложение при первом запуске сразу берёт его.
    choose_color
    local entry name pkg _act dir perms apk dv av out newer
    for entry in "${APPS[@]}"; do
        IFS='|' read -r name pkg _act dir perms <<<"$entry"
        apk="$APK_DIR/$name.apk"
        echo "$name ($pkg)"
        [ -f "$apk" ] || { fail "$name: нет файла $apk"; continue; }
        for newer in "$ROOT/apps/$dir/build/app.apk" "$ROOT/apps/$dir/build/$name.apk"; do
            [ -f "$newer" ] && [ "$newer" -nt "$apk" ] && echo "    ! сборка $newer новее, чем apk/$name.apk — скопируйте её в apk/"
        done
        dv=""; installed "$pkg" && dv=$(dev_version "$pkg")
        av=$(apk_version "$apk")
        local need=1
        if [ -n "$dv" ] && [ -n "$av" ]; then
            if [ "$av" = "$dv" ]; then need=0; skip "$name: уже стоит, та же версия $dv"
            elif [ "$av" -lt "$dv" ]; then need=0; skip "$name: на телефоне новее ($dv > $av)"; fi
        fi
        if [ "$need" = 1 ]; then
            local what="установить"; [ -n "$dv" ] && what="обновить ${dv}→${av:-?}"
            if [ "$APPLY" = 1 ]; then
                out=$(adb_ install -r "$apk")
                if echo "$out" | grep -q '^Success'; then done_ "$name: ${what}"
                elif echo "$out" | grep -q 'INSTALL_FAILED_VERSION_DOWNGRADE'; then skip "$name: на телефоне новее"
                else fail "$name: установка не удалась: $(echo "$out" | grep -m1 -E 'Failure|Error|error' || echo "$out" | tail -1)"; continue; fi
            else
                plan "$name: $what"
            fi
        fi
        [ "$perms" = "-" ] && continue   # пакет без кода: прав не нужно
        # Права и роли — идемпотентно, и для уже стоящих.
        if [ "$APPLY" = 1 ]; then
            installed "$pkg" || continue
            # shellcheck disable=SC2086
            grant_perms "$pkg" $perms
        else
            plan "$name: выдать WRITE_SECURE_SETTINGS${perms:+ и $perms}"
        fi
    done

    echo "Роли"
    # Блокировка экрана красной кнопкой: DeviceAdmin лаунчера (только force-lock).
    if sh_ dumpsys device_policy | grep -q "$LAUNCHER_PKG/.LockAdmin"; then skip "KeyLauncher уже администратор устройства"
    elif [ "$APPLY" = 1 ]; then
        if installed "$LAUNCHER_PKG"; then sh_ dpm set-active-admin "$LAUNCHER_PKG/.LockAdmin" >/dev/null; done_ "KeyLauncher: DeviceAdmin (блокировка красной кнопкой; снять: Настройки → Безопасность → Администраторы)"; fi
    else plan "dpm set-active-admin $LAUNCHER_PKG/.LockAdmin"; fi

    local cur
    cur=$(sh_ telecom get-default-dialer)
    if [ "$cur" = "$DIALER_PKG" ]; then skip "звонилка по умолчанию уже KeyPhone"
    elif [ "$APPLY" = 1 ]; then
        if installed "$DIALER_PKG"; then
            echo "  звонилка по умолчанию была: ${cur:-<системная>} (откат: adb shell telecom set-default-dialer com.android.dialer)"
            sh_ telecom set-default-dialer "$DIALER_PKG" >/dev/null
            [ "$(sh_ telecom get-default-dialer)" = "$DIALER_PKG" ] && done_ "звонилка по умолчанию: KeyPhone" || fail "не удалось назначить KeyPhone звонилкой"
        fi
    else plan "telecom set-default-dialer $DIALER_PKG (сейчас: ${cur:-<системная>})"; fi

    cur=$(sh_ settings get secure sms_default_application)
    if [ "$cur" = "$SMS_PKG" ]; then skip "SMS по умолчанию уже KeySMS"
    elif [ "$APPLY" = 1 ]; then
        if installed "$SMS_PKG"; then
            echo "  SMS по умолчанию было: $cur (откат: adb shell settings put secure sms_default_application com.android.mms)"
            sh_ settings put secure sms_default_application "$SMS_PKG" >/dev/null
            done_ "SMS по умолчанию: KeySMS"
        fi
    else plan "SMS по умолчанию → $SMS_PKG (сейчас: $cur)"; fi
    if [ "$APPLY" = 1 ]; then
        installed "$SMS_PKG" && sh_ appops set "$SMS_PKG" WRITE_SMS allow >/dev/null
        installed io.github.keymusic && sh_ appops set io.github.keymusic WRITE_SETTINGS allow >/dev/null
    else
        plan "appops: $SMS_PKG WRITE_SMS allow, io.github.keymusic WRITE_SETTINGS allow"
    fi

    echo "Клавиатура"
    cur=$(sh_ settings get secure default_input_method)
    if [ "$cur" = "$IME_ID" ]; then skip "клавиатура по умолчанию уже TT9"
    elif [ "$APPLY" = 1 ]; then
        if installed "$IME_PKG"; then
            echo "  клавиатура была: $cur (откат: adb shell ime set $cur)"
            sh_ ime enable "$IME_ID" >/dev/null
            sh_ ime set "$IME_ID" >/dev/null
            if [ "$(sh_ settings get secure default_input_method)" = "$IME_ID" ]; then
                done_ "клавиатура по умолчанию: TT9"
                echo "  ! Русский в TT9 включается на телефоне: значок TT9 → Languages → Languages → Русский, затем Load Selected (~5 мин)."
            else fail "не удалось назначить TT9 клавиатурой"; fi
        fi
    else plan "ime enable/set $IME_ID (сейчас: $cur); русский язык потом включить в настройках TT9"; fi

    echo "Режим мыши"
    clean_mouse_list
}

# ================================================================ 2. debloat
BACKUP_DIR="$DEBLOAT_DIR/backup/$STAMP"
backup_pkg() {  # pkg -> 0, если APK выгружен
    local pkg="$1" apk base dir
    apk=$(sh_ pm path "$pkg" | sed -n 's/^package://p' | head -1)
    [ -n "$apk" ] || return 1
    mkdir -p "$BACKUP_DIR"
    adb_ pull "$apk" "$BACKUP_DIR/$pkg.apk" >/dev/null
    [ -s "$BACKUP_DIR/$pkg.apk" ] || return 1
    # Прошивка одексирована: код лежит в oat/arm/<Имя>.odex рядом с APK.
    base=$(basename "$apk" .apk); dir=$(dirname "$apk")
    adb_ pull "$dir/oat/arm/$base.odex" "$BACKUP_DIR/$pkg.odex" >/dev/null
    [ -s "$BACKUP_DIR/$pkg.odex" ] || rm -f "$BACKUP_DIR/$pkg.odex"
    return 0
}

# Заменитель есть на телефоне — или (в dry-run) будет поставлен шагом install этого же запуска.
will_have() {
    installed "$1" && return 0
    [ "$APPLY" = 0 ] && [ "$DO_INSTALL" = 1 ] || return 1
    local e; for e in "${APPS[@]}"; do case "$e" in *"|$1|"*) [ -f "$APK_DIR/${e%%|*}.apk" ] && return 0 ;; esac; done
    return 1
}

remove_pkg() {  # pkg [заменитель]
    local pkg="$1" repl="${2:-}" out
    if is_protected "$pkg"; then fail "$pkg: в списке «нельзя трогать», не удаляю"; return; fi
    if ! installed "$pkg"; then skip "$pkg: уже удалён"; return; fi
    local r
    for r in $(echo "$repl" | tr '+' ' '); do   # несколько заменителей через «+»
        will_have "$r" || { skip "$pkg: оставлен, заменитель $r не установлен"; return; }
    done
    if [ "$pkg" = com.coooie.ime.t9ime ] && [ "$APPLY" = 1 ] && [ "$(sh_ settings get secure default_input_method)" != "$IME_ID" ]; then
        skip "$pkg: оставлен, клавиатура по умолчанию не TT9"; return
    fi
    if [ "$APPLY" = 0 ]; then plan "удалить $pkg${repl:+ (заменён $repl)}"; return; fi
    if ! backup_pkg "$pkg"; then fail "$pkg: не удалось выгрузить APK, не удаляю"; return; fi
    out=$(sh_ pm uninstall -k --user 0 "$pkg")
    if echo "$out" | grep -q '^Success'; then done_ "удалён $pkg"; else fail "$pkg: $out"; fi
}

step_debloat() {
    step "2. Удаление стоковых пакетов"
    echo "  ! Вернуть удалённое почти нельзя: pm install-existing на Android 6 нет, гарантированно — только сброс."
    echo "    APK и odex каждого удаляемого пакета сохраняются в debloat/backup/<дата>/."
    local p r s
    echo "Мусор"
    for p in "${JUNK[@]}"; do remove_pkg "$p"; done
    echo "Заменённые приложения"
    for r in "${REPLACED[@]}"; do IFS='|' read -r s p <<<"$r"; remove_pkg "$s" "$p"; done
    IFS='|' read -r s p <<<"$CONTACTS_STOCK"
    if [ "$REMOVE_CONTACTS" = 1 ]; then
        remove_pkg "$s" "$p"
    elif installed "$s"; then
        skip "$s: оставлен (импорт SIM-контактов; удалить — флаг --remove-contacts). Значок скрывает KeyLauncher"
    fi
    echo "Лаунчер"
    IFS='|' read -r s p <<<"$LAUNCHER_STOCK"
    if installed "$s" && will_have "$p" && [ -n "$AAPT2" ] && ! "$AAPT2" dump badging "$APK_DIR/KeyLauncher.apk" | grep -q "provides-component:'launcher'"; then
        fail "$s: KeyLauncher.apk не объявляет HOME, стоковый лаунчер не удаляю"
    else
        remove_pkg "$s" "$p"
    fi
    if [ "$APPLY" = 1 ]; then
        local left
        left=$(sh_ pm list packages | sed 's/^package://' | grep -xF -e "$(printf '%s\n' "${JUNK[@]}")" || true)
        [ -n "$left" ] && echo "  ! остались из списка мусора: $(echo "$left" | tr '\n' ' ')"
    fi
}

# ================================================================ 3. adoptable storage
private_uuid() { sh_ sm list-volumes all | awk '$1 ~ /^private:/ && $2=="mounted" && $3!="null" {print $3; exit}'; }

finish_adopt() {  # uuid
    local uuid="$1" cur
    cur=$(sh_ sm get-primary-storage-uuid)
    if [ "$cur" = "$uuid" ]; then skip "общая память (фото, музыка, загрузки) уже на карте"
    elif [ "$APPLY" = 1 ]; then
        echo "  переношу общую память на карту (может занять несколько минут)…"
        out=$(sh_ pm move-primary-storage "$uuid")
        echo "$out" | grep -q 'Success' && done_ "общая память перенесена на карту" || fail "move-primary-storage: $out"
    else plan "pm move-primary-storage $uuid"; fi

    cur=$(sh_ settings get global default_install_location)
    if [ "$cur" = "2" ]; then skip "установка на карту по умолчанию уже включена"
    elif [ "$APPLY" = 1 ]; then
        sh_ settings put global default_install_location 2 >/dev/null
        done_ "установка на карту по умолчанию: $(sh_ pm get-install-location)"
    else plan "settings put global default_install_location 2"; fi

    echo "  Приложения Key* не переносятся. Перенести вручную: Настройки → Приложения → <приложение> → Хранилище → Изменить,"
    echo "  или: adb shell pm move-package <пакет> $uuid. Лаунчер, KeyPhone, KeySMS и KeyClock лучше оставить в телефоне:"
    echo "  если карта не смонтируется, перенесённые приложения пропадут."
}

step_adopt() {
    step "3. SD-карта как внутренняя память (adoptable storage)"
    local uuid disk vol mnt fsck used files ans
    uuid=$(private_uuid)
    if [ -n "$uuid" ]; then
        skip "карта уже отформатирована как внутренняя память ($uuid)"
        finish_adopt "$uuid"; return
    fi
    disk=$(sh_ sm list-disks | grep -m1 '^disk:')
    if [ -z "$disk" ]; then skip "SD-карта не найдена (sm list-disks пуст), шаг пропущен"; return; fi
    vol=$(sh_ sm list-volumes all | awk '$1 ~ /^public:/ && $2=="mounted" {print $3; exit}')
    echo "  карта: $disk${vol:+, том $vol}"
    if [ -n "$vol" ] && [ "$vol" != "null" ]; then
        mnt="/storage/$vol"
        used=$(sh_ df "$mnt" | tail -1)
        files=$(sh_ find "$mnt" -type f | wc -l | tr -d ' ')
        echo "  $used"
        echo "  файлов на карте: $files"
        fsck=$(sh_ ls "$mnt" | grep -i '^FSCK.*\.REC$' || true)
        [ -n "$fsck" ] && echo "  ! На карте есть $(echo "$fsck" | wc -l | tr -d ' ') файлов FSCK*.REC — файловая система уже повреждалась. Такая карта ненадёжна как внутренняя память."
    fi
    if [ "$APPLY" = 0 ]; then
        [ -n "${mnt:-}" ] && plan "бэкап карты: adb pull $mnt/ debloat/sdcard_backup/<дата>/"
        plan "sm set-force-adoptable true; sm partition $disk private  (КАРТА БУДЕТ СТЁРТА, спросит YES)"
        plan "pm move-primary-storage <uuid>; settings put global default_install_location 2"
        return
    fi
    if [ -n "${mnt:-}" ] && [ "${files:-0}" != "0" ]; then
        local bdir="$DEBLOAT_DIR/sdcard_backup/$STAMP"
        mkdir -p "$bdir"
        echo "  бэкап карты в $bdir …"
        adb -s "$SERIAL" pull "$mnt/" "$bdir/" </dev/null || { fail "бэкап карты не удался, форматирование отменено"; return; }
        done_ "бэкап карты: $bdir"
    fi
    if [ "$YES_WIPE" != 1 ]; then
        printf '  Карта %s будет СТЁРТА и станет внутренней памятью. Введите YES для продолжения: ' "$disk"
        read -r ans </dev/tty || ans=""
        [ "$ans" = "YES" ] || { skip "форматирование карты отменено пользователем"; return; }
    fi
    sh_ sm set-force-adoptable true >/dev/null
    echo "  форматирую (обычно 15–60 с, команда ничего не выводит)…"
    sh_ sm partition "$disk" private
    local _i
    for _i in $(seq 1 60); do
        uuid=$(private_uuid); [ -n "$uuid" ] && break
        sleep 2
    done
    if [ -z "$uuid" ]; then fail "карта не появилась как private-том за 2 минуты; проверьте: adb shell sm list-volumes all"; return; fi
    done_ "карта отформатирована как внутренняя память ($uuid)"
    finish_adopt "$uuid"
}

# ================================================================ запуск
[ "$DO_INSTALL" = 1 ] && step_install
[ "$DO_DEBLOAT" = 1 ] && step_debloat
[ "$DO_ADOPT" = 1 ] && step_adopt

# Перезагрузка: приложения перечитывают цвет, система — роли и удалённые пакеты, карта монтируется как обычно.
if [ "$APPLY" = 1 ] && [ "$REBOOT" = 1 ]; then
    step "Перезагрузка"
    echo "  перезагружаю телефон…"
    adb_ reboot >/dev/null
    sleep 5
    adb -s "$SERIAL" wait-for-device </dev/null
    booted=""
    for _i in $(seq 1 90); do
        [ "$(sh_ getprop sys.boot_completed)" = "1" ] && { booted=1; break; }
        sleep 2
    done
    if [ -n "$booted" ]; then
        sleep 5   # лаунчер и ресиверы BOOT_COMPLETED
        done_ "телефон перезагружен"
    else
        fail "телефон не загрузился за 3 минуты (adb видит его, но sys.boot_completed не 1)"
    fi
elif [ "$APPLY" = 0 ]; then
    [ "$REBOOT" = 1 ] && { echo; plan "перезагрузить телефон (отключить: --no-reboot)"; }
fi

step "Проверки"
for p in com.android.dialer com.android.mms com.android.phone com.android.systemui; do
    installed "$p" || echo "  ! НЕТ системного пакета $p"
done
ime=$(sh_ settings get secure default_input_method)
echo "  клавиатура: $ime"
installed "${ime%%/*}" || echo "  ! пакета клавиатуры ${ime%%/*} нет — текст набрать нельзя (adb shell ime set $IME_ID)"
echo "  звонилка: $(sh_ telecom get-default-dialer) · SMS: $(sh_ settings get secure sms_default_application)"
echo "  установка: $(sh_ pm get-install-location)"
c=$(sh_ settings get global "$COLOR_KEY"); case "$c" in [0-7]) echo "  цвет приложений: ${COLOR_NAMES[$c]}" ;; esac
mk=$(sh_ settings get global mouse_support_list | tr ',' '\n' | grep '^io\.github\.key' | tr '\n' ' ')
[ -n "$mk" ] && echo "  ! в режиме мыши: $mk"
if installed com.coooie.ime.t9ime && ! sh_ pm list packages com.sprd | grep -q '^package:com\.sprd'; then
    echo "  ! нет ни одного пакета com.sprd*: T9-клавиатура будет показывать «Nikie soft envirnment error 2» (поставьте apk/T9Support.apk)"
fi
sh_ dumpsys meminfo | grep -E 'Total RAM|Free RAM' | sed 's/^ */  /'
sh_ df | grep -E 'emulated|expand' | grep -v 'Permission denied' | sed 's/^ */  /'

if [ "$APPLY" = 1 ] && [ "$REBOOT" = 0 ] && [ "$DO_INSTALL" = 1 ] && installed "$LAUNCHER_PKG"; then
    # Без перезагрузки — перезапуск лаунчера: прошивка заново решает про курсор при смене пакета наверху.
    sh_ am force-stop "$LAUNCHER_PKG" >/dev/null
    sh_ am start -n "$LAUNCHER_PKG/.LauncherActivity" >/dev/null
    installed com.qiku.android.launcher2 && echo "  ! стоковый лаунчер ещё стоит: при нажатии «домой» выберите KeyLauncher → Всегда"
fi

step "Итог"
echo "  сделано: ${#R_DONE[@]} · пропущено: ${#R_SKIP[@]} · ошибок: ${#R_FAIL[@]}"
if [ "${#R_FAIL[@]}" -gt 0 ]; then
    for p in "${R_FAIL[@]}"; do echo "  ✗ $p"; done
    exit 1
fi
exit 0
