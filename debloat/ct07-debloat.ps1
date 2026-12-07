<#
.SYNOPSIS
  Деблоатер Ctyon CT07 для Windows: ставит приложения Key* из apk\, удаляет стоковый мусор и заменённые
  стоковые приложения, включает adoptable storage (SD-карта как внутренняя память), перезагружает телефон.
  Та же логика, что в ct07-debloat.sh (macOS/Linux).

.DESCRIPTION
  По умолчанию только показывает план (dry-run). Изменения — только с -Apply.
  Запуск: ct07-debloat.bat [параметры]  (или powershell -ExecutionPolicy Bypass -File ct07-debloat.ps1 ...)

    ct07-debloat.bat                          план всех шагов для подключённого телефона
    ct07-debloat.bat -Apply                   выполнить всё: install -> debloat -> adopt-sd -> перезагрузка
    ct07-debloat.bat -Apply -Install          только приложения
    ct07-debloat.bat -Apply -Debloat -RemoveContacts
    ct07-debloat.bat -Apply -AdoptSd [-YesWipeSd]
    ct07-debloat.bat -Apply -Color red        цвет всех Key* без меню (номер 1-8 или имя)
    ct07-debloat.bat -Apply -NoReboot         без перезагрузки в конце

  Цвета: 1 синий/blue 2 сирень/lilac 3 бирюза/teal 4 зелёный/green 5 янтарь/amber
         6 оранжевый/orange 7 красный/red 8 роза/rose. Без -Color при установке покажет меню (стрелки + Enter).

  Нужен adb: в PATH, в папке platform-tools рядом со скриптом или в Android SDK.
  Работает в Windows PowerShell 5.1 (есть в Windows 10/11) и PowerShell 7.
#>
[CmdletBinding()]
param(
    [switch]$Apply,
    [switch]$DryRun,
    [switch]$Install,
    [switch]$Debloat,
    [switch]$AdoptSd,
    [switch]$RemoveContacts,
    [switch]$YesWipeSd,
    [switch]$NoReboot,
    [string]$Color = ""
)

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$OutputEncoding = [Text.Encoding]::UTF8

$Root = Split-Path -Parent $PSScriptRoot
$ApkDir = Join-Path $Root 'apk'
$DebloatDir = $PSScriptRoot
$Stamp = Get-Date -Format 'yyyy-MM-dd_HHmmss'

if ($DryRun) { $Apply = $false }
if (-not ($Install -or $Debloat -or $AdoptSd)) { $Install = $true; $Debloat = $true; $AdoptSd = $true }

# ---------------------------------------------------------------- данные
# Приложения: APK, пакет, каталог в apps\, runtime-права
$Apps = @(
    @{ Name = 'KeyLauncher'; Pkg = 'io.github.keylauncher'; Dir = 'launcher'; Perms = @() },
    @{ Name = 'KeyCalc';     Pkg = 'io.github.keycalc';     Dir = 'calc';     Perms = @() },
    @{ Name = 'KeyClock';    Pkg = 'io.github.keyclock';    Dir = 'clock';    Perms = @() },
    @{ Name = 'KeyGallery';  Pkg = 'io.github.keygallery';  Dir = 'gallery';  Perms = @('READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE') },
    @{ Name = 'KeyRecorder'; Pkg = 'io.github.keyrec';      Dir = 'recorder'; Perms = @('RECORD_AUDIO', 'READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE') },
    @{ Name = 'KeyFiles';    Pkg = 'io.github.keyfiles';    Dir = 'files';    Perms = @('READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE') },
    @{ Name = 'KeyCalendar'; Pkg = 'io.github.keycal';      Dir = 'calendar'; Perms = @('READ_CALENDAR', 'WRITE_CALENDAR') },
    @{ Name = 'KeyMusic';    Pkg = 'io.github.keymusic';    Dir = 'music';    Perms = @('READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE') },
    @{ Name = 'KeyContacts'; Pkg = 'io.github.keycontacts'; Dir = 'contacts'; Perms = @('READ_CONTACTS', 'WRITE_CONTACTS', 'CALL_PHONE', 'READ_PHONE_STATE', 'READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE') },
    @{ Name = 'KeyPhone';    Pkg = 'io.github.keyphone';    Dir = 'phone';    Perms = @('CALL_PHONE', 'READ_CALL_LOG', 'WRITE_CALL_LOG', 'READ_CONTACTS', 'READ_PHONE_STATE') },
    @{ Name = 'KeySMS';      Pkg = 'io.github.keysms';      Dir = 'sms';      Perms = @('READ_SMS', 'SEND_SMS', 'RECEIVE_SMS', 'RECEIVE_MMS', 'RECEIVE_WAP_PUSH', 'READ_CONTACTS', 'READ_PHONE_STATE', 'CALL_PHONE') },
    @{ Name = 'KeyGames';    Pkg = 'io.github.keygames';    Dir = 'games';    Perms = @() },
    # Пустышка без кода: T9-клавиатура Nikie требует пакет «com.sprd*», иначе на каждое нажатие
    # «Nikie soft envirnment error 2». Единственный такой стоковый пакет — калькулятор (apps\t9support).
    @{ Name = 'T9Support';   Pkg = 'com.sprd.t9env';        Dir = 't9support'; Perms = $null },
    # Клавиатура Traditional T9 v60.0 full (последняя с Android 6; словари внутри APK: у lite загрузка словаря
    # падает, в прошивке нет корня ISRG Root X1). Заменяет стоковую Nikie, которая шлёт набранное на s.coooie.com:9092.
    @{ Name = 'TT9';         Pkg = 'io.github.sspanak.tt9'; Dir = '-';         Perms = $null }
)
$LauncherPkg = 'io.github.keylauncher'
$DialerPkg = 'io.github.keyphone'
$SmsPkg = 'io.github.keysms'
$ImePkg = 'io.github.sspanak.tt9'
$ImeId = 'io.github.sspanak.tt9/.ime.TraditionalT9'

# Палитра — ThemeColors.SEEDS во всех приложениях (индекс 0–7). Общий цвет по умолчанию приложения
# читают из Settings.Global keyapps_accent (ThemeColors.defaultSeed), пока цвет не выбран в самом приложении.
$ColorNames = @('Синий', 'Сирень', 'Бирюза', 'Зелёный', 'Янтарь', 'Оранжевый', 'Красный', 'Роза')
$ColorRgb = @('0B57D0', '6750A4', '006A6A', '386A20', '7D5700', 'B3541E', 'B3261E', '9C4146')
# Запасные цвета консоли, если терминал не умеет 24-битный цвет.
$ColorConsole = @('DarkBlue', 'DarkMagenta', 'DarkCyan', 'DarkGreen', 'DarkYellow', 'Red', 'DarkRed', 'Magenta')
$ColorKey = 'keyapps_accent'

# Мусор: удаляется всегда (проверено на CT07 2026-11-30, все ответили Success).
$Junk = @(
    'com.adups.fota', 'com.adups.fota.sysoper',
    'com.mediatek.mtklogger', 'com.mediatek.engineermode', 'com.mediatek.atci.service', 'com.mediatek.configurecheck',
    'com.mediatek.lbs.em2.ui', 'com.mediatek.ygps', 'com.mtk.telephony', 'com.mediatek.bluetooth.dtt',
    'com.mediatek.miravision.ui', 'com.mediatek.sysinfo',
    'com.nbbird.hardwareinfo', 'com.nbbsw.compatiblemark', 'com.nbbsw.factory_test', 'com.nbbsw.mmi_test', 'com.android.writeimei',
    'com.mediatek.deviceregister', 'com.tihomobi.sms.indication', 'com.android.utk', 'com.via.bypass', 'com.mediatek.omacp',
    'com.android.exchange', 'com.android.printspooler', 'com.android.bluetoothmidiservice', 'com.android.managedprovisioning',
    'com.android.wallpapercropper', 'com.svox.pico', 'com.mediatek.datatransfer', 'com.mediatek.calendarimporter',
    'com.android.statementservice'
)
# Заменённые стоковые: удаляются, только если заменитель установлен. Лаунчер — последним.
$Replaced = @(
    @('com.sprd.sprdcalculator', 'io.github.keycalc+com.sprd.t9env'),
    @('com.android.deskclock', 'io.github.keyclock'),
    @('com.android.gallery3d', 'io.github.keygallery'),
    @('com.android.soundrecorder', 'io.github.keyrec'),
    @('com.mediatek.filemanager', 'io.github.keyfiles'),
    @('com.android.calendar', 'io.github.keycal'),
    @('com.android.music', 'io.github.keymusic'),
    @('com.coooie.ime.t9ime', 'io.github.sspanak.tt9')
)
$ContactsStock = @('com.android.contacts', 'io.github.keycontacts')
$LauncherStock = @('com.qiku.android.launcher2', 'io.github.keylauncher')

# Нельзя удалять ни при каких условиях (debloat\README.md, «Нельзя трогать»).
$Protected = @(
    'android', 'com.mediatek',
    'com.android.phone', 'com.android.dialer', 'com.android.server.telecom', 'com.android.mms', 'com.android.mms.service',
    'com.android.stk', 'com.mediatek.ims', 'com.mediatek.gba', 'com.mediatek.wfo.impl', 'com.android.carrierconfig',
    'com.android.systemui', 'com.android.settings', 'com.android.shell', 'com.android.defcontainer', 'com.android.packageinstaller',
    'com.android.externalstorage', 'com.android.documentsui', 'com.mediatek.fwk.plugin', 'com.mediatek.security',
    'com.mediatek.dataprotection', 'com.mediatek.providers.drm', 'com.android.inputdevices', 'com.android.keychain',
    'com.android.location.fused', 'com.android.provision', 'com.android.onetimeinitializer', 'com.android.webview',
    'com.android.captiveportallogin',
    'com.mediatek.camera', 'com.android.musicfx', 'com.android.fmradio', 'com.topwise.flashlight', 'com.android.browser',
    'com.android.bluetooth', 'com.mediatek.schpwronoff', 'com.mediatek.batterywarning'
)

# ---------------------------------------------------------------- вывод и отчёт
$script:RDone = New-Object System.Collections.Generic.List[string]
$script:RSkip = New-Object System.Collections.Generic.List[string]
$script:RFail = New-Object System.Collections.Generic.List[string]
function Ok([string]$m)   { $script:RDone.Add($m); Write-Host "  + $m" -ForegroundColor Green }
function Skip([string]$m) { $script:RSkip.Add($m); Write-Host "  . $m" -ForegroundColor DarkGray }
function Fail([string]$m) { $script:RFail.Add($m); Write-Host "  x $m" -ForegroundColor Red }
function Plan([string]$m) { Write-Host "  -> [план] $m" -ForegroundColor Cyan }
function Warn([string]$m) { Write-Host "  ! $m" -ForegroundColor Yellow }
function Step([string]$m) { Write-Host ""; Write-Host "== $m ==" -ForegroundColor White }
function Die([string]$m)  { Write-Host "ОШИБКА: $m" -ForegroundColor Red; Stop-Log; exit 1 }

$script:Logging = $false
function Stop-Log { if ($script:Logging) { try { Stop-Transcript | Out-Null } catch {}; $script:Logging = $false } }
if ($Apply) {
    $logDir = Join-Path $DebloatDir 'logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $LogFile = Join-Path $logDir "$Stamp.log"
    try { Start-Transcript -Path $LogFile | Out-Null; $script:Logging = $true } catch {}
}

# ---------------------------------------------------------------- adb
function Find-Adb {
    $c = Get-Command adb -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $cands = @(
        (Join-Path $PSScriptRoot 'platform-tools\adb.exe'),
        (Join-Path $Root 'platform-tools\adb.exe')
    )
    if ($env:ANDROID_HOME) { $cands += (Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe') }
    if ($env:LOCALAPPDATA) { $cands += (Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe') }
    foreach ($p in $cands) { if (Test-Path $p) { return $p } }
    return $null
}
$AdbExe = Find-Adb
if (-not $AdbExe) { Die "adb не найден. Установите platform-tools (https://developer.android.com/tools/releases/platform-tools), добавьте в PATH или распакуйте папку platform-tools рядом со скриптом." }

# Вывод adb строками, без \r и пустых строк (stderr тоже — как текст).
# Аргументы передаются массивом, а команда для телефона — одной строкой: так «-s», «-k», «--user» не примет
# за параметры сама PowerShell. adb shell склеивает аргументы через пробел, поэтому строка == как в bash.
function AdbArgs([string[]]$a) { & $AdbExe @a 2>&1 | ForEach-Object { "$_".TrimEnd("`r") } | Where-Object { $_ -ne '' } }
function Adb([string[]]$a)     { AdbArgs (@('-s', $script:Serial) + $a) }
function Sh([string]$cmd)      { AdbArgs @('-s', $script:Serial, 'shell', $cmd) }
function Sh1([string]$cmd)     { ((Sh "$cmd") -join "`n").Trim() }

$Serial = $env:ANDROID_SERIAL
if (-not $Serial) {
    foreach ($l in (AdbArgs @('devices'))) {
        if ($l -match '^(\S+)\s+device$' -and $Matches[1] -notmatch '^emulator-') { $Serial = $Matches[1]; break }
    }
}
if (-not $Serial) { Die "телефон не подключён (adb devices пуст). Включите отладку по USB и разрешите её на телефоне." }
$script:Serial = $Serial

$Model = Sh1 "getprop ro.product.model"
if ($Model -ne 'CT07') { Die "устройство $Serial — «$Model», а не CT07. Скрипт работает только с CT07." }

function Test-Installed([string]$p) { @(Sh "pm list packages $p") -contains "package:$p" }
function Test-Protected([string]$p) { $Protected -contains $p }
function Get-DevVersion([string]$p) {
    foreach ($l in (Sh "dumpsys package $p")) { if ($l -match '^\s*versionCode=(\d+)') { return [long]$Matches[1] } }
    return $null
}

# aapt2 (если стоит Android SDK) — чтобы сравнивать версии и проверять, что KeyLauncher объявляет HOME.
$Aapt2 = $null
$sdks = @()
if ($env:ANDROID_HOME) { $sdks += $env:ANDROID_HOME }
if ($env:LOCALAPPDATA) { $sdks += (Join-Path $env:LOCALAPPDATA 'Android\Sdk') }
foreach ($s in $sdks) {
    $bt = Join-Path $s 'build-tools'
    if (Test-Path $bt) {
        $last = Get-ChildItem $bt -Directory | Sort-Object { try { [version]$_.Name } catch { [version]'0.0' } } | Select-Object -Last 1
        if ($last -and (Test-Path (Join-Path $last.FullName 'aapt2.exe'))) { $Aapt2 = Join-Path $last.FullName 'aapt2.exe'; break }
    }
}
function Get-ApkBadging([string]$apk) { if ($Aapt2) { & $Aapt2 dump badging $apk 2>$null } }
function Get-ApkVersion([string]$apk) {
    foreach ($l in (Get-ApkBadging $apk)) { if ($l -match "^package: .*versionCode='(\d+)'") { return [long]$Matches[1] } }
    return $null
}

Write-Host "CT07 $Serial, прошивка $(Sh1 "getprop ro.build.display.id"), Android $(Sh1 "getprop ro.build.version.release")"
if ($Apply) { Write-Host "Режим: ВЫПОЛНЕНИЕ (лог: $LogFile)" -ForegroundColor Yellow }
else { Write-Host "Режим: dry-run, ничего не меняется (для выполнения добавьте -Apply)" }
if (-not $Aapt2) { Write-Host "(aapt2 не найден: версии APK не сравниваются, приложения будут переустановлены)" -ForegroundColor DarkGray }

# ================================================================ цвет
function Get-ColorIndex([string]$c) {
    switch -Regex ($c.ToLower()) {
        '^(1|синий|blue)$'                 { return 0 }
        '^(2|сирень|lilac|purple)$'        { return 1 }
        '^(3|бирюза|teal)$'                { return 2 }
        '^(4|зелёный|зеленый|green)$'      { return 3 }
        '^(5|янтарь|amber)$'               { return 4 }
        '^(6|оранжевый|orange)$'           { return 5 }
        '^(7|красный|red)$'                { return 6 }
        '^(8|роза|rose|pink)$'             { return 7 }
    }
    return $null
}

# Меню стрелками. Рисуется через [Console] — в лог (transcript) не попадает.
# Пункты 0–7 — цвета, 8 — «не менять». Возвращает номер пункта.
function Show-ColorMenu([int]$sel) {
    $n = 9
    $esc = [char]27
    $vt = $false
    try { $vt = [bool]$Host.UI.SupportsVirtualTerminal } catch {}
    $width = 70
    try { $width = [Math]::Max(40, [Console]::WindowWidth - 1) } catch {}
    $fg = [Console]::ForegroundColor; $bg = [Console]::BackgroundColor
    $draw = {
        [Console]::WriteLine(('  Стрелки - выбрать, Enter - готово, 1-8 - сразу, Esc - не менять').PadRight($width))
        for ($i = 0; $i -lt $n; $i++) {
            $mark = '    '; if ($i -eq $sel) { $mark = '  > ' }
            if ($i -eq $sel) { [Console]::ForegroundColor = 'White' } else { [Console]::ForegroundColor = 'Gray' }
            [Console]::Write($mark)
            if ($i -lt 8) {
                $h = $ColorRgb[$i]
                if ($vt) {
                    $r = [Convert]::ToInt32($h.Substring(0, 2), 16); $g = [Convert]::ToInt32($h.Substring(2, 2), 16); $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
                    [Console]::Write("$esc[48;2;$r;$g;${b}m      $esc[0m")
                } else {
                    [Console]::BackgroundColor = $ColorConsole[$i]; [Console]::Write('      '); [Console]::BackgroundColor = $bg
                }
                if ($i -eq $sel) { [Console]::ForegroundColor = 'White' }
                $text = " $($i + 1)  $($ColorNames[$i])"
            } else {
                $text = '          Не менять (у каждого приложения свой)'
            }
            [Console]::WriteLine($text.PadRight($width - 10))
            [Console]::ForegroundColor = $fg
        }
    }
    try {
        [Console]::CursorVisible = $false
        & $draw
        $top = [Console]::CursorTop - ($n + 1)       # после первой отрисовки: учитывает прокрутку окна
        while ($true) {
            $k = [Console]::ReadKey($true)
            switch ($k.Key) {
                'UpArrow'   { $sel = ($sel + $n - 1) % $n }
                'DownArrow' { $sel = ($sel + 1) % $n }
                'K'         { $sel = ($sel + $n - 1) % $n }
                'J'         { $sel = ($sel + 1) % $n }
                'Enter'     { return $sel }
                'Escape'    { return 8 }
                'Q'         { return 8 }
            }
            if ($k.KeyChar -ge [char]'1' -and $k.KeyChar -le [char]'8') { return ([int][string]$k.KeyChar) - 1 }
            [Console]::SetCursorPosition(0, $top)
            & $draw
        }
    } finally {
        [Console]::ForegroundColor = $fg; [Console]::BackgroundColor = $bg
        [Console]::CursorVisible = $true
    }
}

function Select-AppColor {
    Write-Host "Цвет приложений"
    $cur = Sh1 "settings get global $ColorKey"
    $curIdx = $null; if ($cur -match '^[0-7]$') { $curIdx = [int]$cur }
    if ($null -ne $curIdx) { Write-Host "  сейчас: $($ColorNames[$curIdx])" } else { Write-Host "  сейчас: свой у каждого приложения" }
    $idx = $null
    if ($Color) {
        $idx = Get-ColorIndex $Color
        if ($null -eq $idx) { Die "-Color ${Color}: неизвестный цвет (1-8 или имя, см. Get-Help)" }
    } elseif ($Apply -and -not [Console]::IsInputRedirected) {
        $start = 8; if ($null -ne $curIdx) { $start = $curIdx }
        $idx = Show-ColorMenu $start
        if ($idx -eq 8) { Skip "цвет приложений не меняется"; return }
    } else {
        Plan "с -Apply покажет меню выбора цвета (или задайте -Color 1-8)"; return
    }
    if ($curIdx -eq $idx) { Skip "цвет уже $($ColorNames[$idx])"; return }
    if ($Apply) {
        Sh "settings put global $ColorKey $idx" | Out-Null
        if ((Sh1 "settings get global $ColorKey") -eq "$idx") {
            Ok "цвет всех приложений: $($ColorNames[$idx]) (где цвет уже выбран в самом приложении, останется свой)"
        } else { Fail "не удалось записать $ColorKey" }
    } else {
        Plan "цвет всех приложений: $($ColorNames[$idx]) (settings put global $ColorKey $idx)"
    }
}

# ================================================================ 1. приложения
function Clear-MouseList {
    $cur = Sh1 "settings get global mouse_support_list"
    $items = @($cur -split ',' | Where-Object { $_ -and $_ -notmatch '^(io\.github\.key|com\.sprd\.t9env$|io\.github\.sspanak\.tt9$)' })
    $new = ''; if ($items.Count -gt 0) { $new = ($items -join ',') + ',' }
    if ($cur -eq $new) { Skip "mouse_support_list: приложений Key* нет"; return }
    if ($Apply) {
        Write-Host "  mouse_support_list было: $cur"
        Sh "settings put global mouse_support_list '$new'" | Out-Null
        Ok "Key* убраны из mouse_support_list (режим мыши)"
    } else { Plan "убрать Key* из mouse_support_list" }
}

function Grant-Perms([string]$pkg, [string[]]$perms) {
    $out = Sh1 "pm grant $pkg android.permission.WRITE_SECURE_SETTINGS"
    if ($out) { Write-Host "    WRITE_SECURE_SETTINGS: $(($out -split "`n")[0])" }
    foreach ($p in $perms) {
        $out = Sh1 "pm grant $pkg android.permission.$p"
        if ($out) { Fail "${pkg}: не выдано ${p}: $(($out -split "`n")[0])" }
    }
}

function Invoke-InstallStep {
    Step "1. Приложения Key* из apk\"
    # Цвет пишется ДО установки: свежее приложение при первом запуске сразу берёт его.
    Select-AppColor
    foreach ($a in $Apps) {
        $name = $a.Name; $pkg = $a.Pkg
        $apk = Join-Path $ApkDir "$name.apk"
        Write-Host "$name ($pkg)"
        if (-not (Test-Path $apk)) { Fail "${name}: нет файла $apk"; continue }
        foreach ($b in @((Join-Path $Root "apps\$($a.Dir)\build\app.apk"), (Join-Path $Root "apps\$($a.Dir)\build\$name.apk"))) {
            if ((Test-Path $b) -and ((Get-Item $b).LastWriteTime -gt (Get-Item $apk).LastWriteTime)) {
                Warn "сборка $b новее, чем apk\$name.apk — скопируйте её в apk\"
            }
        }
        $dv = $null; if (Test-Installed $pkg) { $dv = Get-DevVersion $pkg }
        $av = Get-ApkVersion $apk
        $need = $true
        if ($null -ne $dv -and $null -ne $av) {
            if ($av -eq $dv) { $need = $false; Skip "${name}: уже стоит, та же версия $dv" }
            elseif ($av -lt $dv) { $need = $false; Skip "${name}: на телефоне новее ($dv > $av)" }
        }
        if ($need) {
            $what = 'установить'
            if ($null -ne $dv) { $avs = '?'; if ($null -ne $av) { $avs = "$av" }; $what = "обновить $dv -> $avs" }
            if ($Apply) {
                $out = @(Adb @('install', '-r', $apk))
                if ($out -match '^Success') { Ok "${name}: $what" }
                elseif ($out -match 'INSTALL_FAILED_VERSION_DOWNGRADE') { Skip "${name}: на телефоне новее" }
                else {
                    $err = @($out | Where-Object { $_ -match 'Failure|Error|error' })
                    if ($err.Count -eq 0) { $err = @($out | Select-Object -Last 1) }
                    Fail "${name}: установка не удалась: $($err[0])"; continue
                }
            } else { Plan "${name}: $what" }
        }
        if ($null -eq $a.Perms) { continue }   # пакет без кода: прав не нужно
        # Права и роли — идемпотентно, и для уже стоящих.
        if ($Apply) {
            if (Test-Installed $pkg) { Grant-Perms $pkg $a.Perms }
        } else {
            $extra = ''; if ($a.Perms.Count -gt 0) { $extra = " и $($a.Perms -join ' ')" }
            Plan "${name}: выдать WRITE_SECURE_SETTINGS$extra"
        }
    }

    Write-Host "Роли"
    # Блокировка экрана красной кнопкой: DeviceAdmin лаунчера (только force-lock).
    if (@(Sh "dumpsys device_policy") -match [regex]::Escape("$LauncherPkg/.LockAdmin")) { Skip "KeyLauncher уже администратор устройства" }
    elseif ($Apply) {
        if (Test-Installed $LauncherPkg) {
            Sh "dpm set-active-admin $LauncherPkg/.LockAdmin" | Out-Null
            Ok "KeyLauncher: DeviceAdmin (блокировка красной кнопкой; снять: Настройки -> Безопасность -> Администраторы)"
        }
    } else { Plan "dpm set-active-admin $LauncherPkg/.LockAdmin" }

    $cur = Sh1 "telecom get-default-dialer"
    if ($cur -eq $DialerPkg) { Skip "звонилка по умолчанию уже KeyPhone" }
    elseif ($Apply) {
        if (Test-Installed $DialerPkg) {
            $was = $cur; if (-not $was) { $was = '<системная>' }
            Write-Host "  звонилка по умолчанию была: $was (откат: adb shell telecom set-default-dialer com.android.dialer)"
            Sh "telecom set-default-dialer $DialerPkg" | Out-Null
            if ((Sh1 "telecom get-default-dialer") -eq $DialerPkg) { Ok "звонилка по умолчанию: KeyPhone" } else { Fail "не удалось назначить KeyPhone звонилкой" }
        }
    } else { $was = $cur; if (-not $was) { $was = '<системная>' }; Plan "telecom set-default-dialer $DialerPkg (сейчас: $was)" }

    $cur = Sh1 "settings get secure sms_default_application"
    if ($cur -eq $SmsPkg) { Skip "SMS по умолчанию уже KeySMS" }
    elseif ($Apply) {
        if (Test-Installed $SmsPkg) {
            Write-Host "  SMS по умолчанию было: $cur (откат: adb shell settings put secure sms_default_application com.android.mms)"
            Sh "settings put secure sms_default_application $SmsPkg" | Out-Null
            Ok "SMS по умолчанию: KeySMS"
        }
    } else { Plan "SMS по умолчанию -> $SmsPkg (сейчас: $cur)" }
    if ($Apply) {
        if (Test-Installed $SmsPkg) { Sh "appops set $SmsPkg WRITE_SMS allow" | Out-Null }
        if (Test-Installed 'io.github.keymusic') { Sh "appops set io.github.keymusic WRITE_SETTINGS allow" | Out-Null }
    } else { Plan "appops: $SmsPkg WRITE_SMS allow, io.github.keymusic WRITE_SETTINGS allow" }

    Write-Host "Клавиатура"
    $cur = Sh1 "settings get secure default_input_method"
    if ($cur -eq $ImeId) { Skip "клавиатура по умолчанию уже TT9" }
    elseif ($Apply) {
        if (Test-Installed $ImePkg) {
            Write-Host "  клавиатура была: $cur (откат: adb shell ime set $cur)"
            Sh "ime enable $ImeId" | Out-Null
            Sh "ime set $ImeId" | Out-Null
            if ((Sh1 "settings get secure default_input_method") -eq $ImeId) {
                Ok "клавиатура по умолчанию: TT9"
                Warn "Русский в TT9 включается на телефоне: значок TT9 -> Languages -> Languages -> Русский, затем Load Selected (~5 мин)."
            } else { Fail "не удалось назначить TT9 клавиатурой" }
        }
    } else { Plan "ime enable/set $ImeId (сейчас: $cur); русский язык потом включить в настройках TT9" }

    Write-Host "Режим мыши"
    Clear-MouseList
}

# ================================================================ 2. debloat
$BackupDir = Join-Path $DebloatDir "backup\$Stamp"
function Backup-Package([string]$pkg) {
    $apk = $null
    foreach ($l in (Sh "pm path $pkg")) { if ($l -match '^package:(.+)$') { $apk = $Matches[1]; break } }
    if (-not $apk) { return $false }
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    $dst = Join-Path $BackupDir "$pkg.apk"
    Adb @('pull', $apk, $dst) | Out-Null
    if (-not (Test-Path $dst) -or (Get-Item $dst).Length -eq 0) { return $false }
    # Прошивка одексирована: код лежит в oat/arm/<Имя>.odex рядом с APK.
    $dir = $apk.Substring(0, $apk.LastIndexOf('/'))
    $base = [IO.Path]::GetFileNameWithoutExtension($apk)
    $odex = Join-Path $BackupDir "$pkg.odex"
    Adb @('pull', "$dir/oat/arm/$base.odex", $odex) | Out-Null
    if ((Test-Path $odex) -and (Get-Item $odex).Length -eq 0) { Remove-Item $odex -Force }
    return $true
}

# Заменитель есть на телефоне — или (в dry-run) будет поставлен шагом install этого же запуска.
function Test-WillHave([string]$p) {
    if (Test-Installed $p) { return $true }
    if ($Apply -or -not $Install) { return $false }
    foreach ($a in $Apps) { if ($a.Pkg -eq $p -and (Test-Path (Join-Path $ApkDir "$($a.Name).apk"))) { return $true } }
    return $false
}

function Remove-StockPackage([string]$pkg, [string]$repl = '') {
    if (Test-Protected $pkg) { Fail "${pkg}: в списке «нельзя трогать», не удаляю"; return }
    if (-not (Test-Installed $pkg)) { Skip "${pkg}: уже удалён"; return }
    if ($repl) {
        foreach ($r in ($repl -split '\+')) {   # несколько заменителей через «+»
            if (-not (Test-WillHave $r)) { Skip "${pkg}: оставлен, заменитель $r не установлен"; return }
        }
    }
    if ($pkg -eq 'com.coooie.ime.t9ime' -and $Apply -and (Sh1 "settings get secure default_input_method") -ne $ImeId) {
        Skip "${pkg}: оставлен, клавиатура по умолчанию не TT9"; return
    }
    if (-not $Apply) { $r = ''; if ($repl) { $r = " (заменён $repl)" }; Plan "удалить $pkg$r"; return }
    if (-not (Backup-Package $pkg)) { Fail "${pkg}: не удалось выгрузить APK, не удаляю"; return }
    $out = Sh1 "pm uninstall -k --user 0 $pkg"
    if ($out -match '^Success') { Ok "удалён $pkg" } else { Fail "${pkg}: $out" }
}

function Invoke-DebloatStep {
    Step "2. Удаление стоковых пакетов"
    Warn "Вернуть удалённое почти нельзя: pm install-existing на Android 6 нет, гарантированно — только сброс."
    Write-Host "    APK и odex каждого удаляемого пакета сохраняются в debloat\backup\<дата>\."
    Write-Host "Мусор"
    foreach ($p in $Junk) { Remove-StockPackage $p }
    Write-Host "Заменённые приложения"
    foreach ($r in $Replaced) { Remove-StockPackage $r[0] $r[1] }
    if ($RemoveContacts) { Remove-StockPackage $ContactsStock[0] $ContactsStock[1] }
    elseif (Test-Installed $ContactsStock[0]) {
        Skip "$($ContactsStock[0]): оставлен (импорт SIM-контактов; удалить — параметр -RemoveContacts). Значок скрывает KeyLauncher"
    }
    Write-Host "Лаунчер"
    $s = $LauncherStock[0]; $p = $LauncherStock[1]
    if ((Test-Installed $s) -and (Test-WillHave $p) -and $Aapt2 -and
        -not (@(Get-ApkBadging (Join-Path $ApkDir 'KeyLauncher.apk')) -match "provides-component:'launcher'")) {
        Fail "${s}: KeyLauncher.apk не объявляет HOME, стоковый лаунчер не удаляю"
    } else { Remove-StockPackage $s $p }
    if ($Apply) {
        $left = @(Sh "pm list packages" | ForEach-Object { $_ -replace '^package:', '' } | Where-Object { $Junk -contains $_ })
        if ($left.Count -gt 0) { Warn "остались из списка мусора: $($left -join ' ')" }
    }
}

# ================================================================ 3. adoptable storage
function Get-PrivateUuid {
    foreach ($l in (Sh "sm list-volumes all")) {
        $f = $l -split '\s+'
        if ($f.Count -ge 3 -and $f[0] -like 'private:*' -and $f[1] -eq 'mounted' -and $f[2] -ne 'null') { return $f[2] }
    }
    return $null
}

function Complete-Adopt([string]$uuid) {
    $cur = Sh1 "sm get-primary-storage-uuid"
    if ($cur -eq $uuid) { Skip "общая память (фото, музыка, загрузки) уже на карте" }
    elseif ($Apply) {
        Write-Host "  переношу общую память на карту (может занять несколько минут)..."
        $out = Sh1 "pm move-primary-storage $uuid"
        if ($out -match 'Success') { Ok "общая память перенесена на карту" } else { Fail "move-primary-storage: $out" }
    } else { Plan "pm move-primary-storage $uuid" }

    $cur = Sh1 "settings get global default_install_location"
    if ($cur -eq '2') { Skip "установка на карту по умолчанию уже включена" }
    elseif ($Apply) {
        Sh "settings put global default_install_location 2" | Out-Null
        Ok "установка на карту по умолчанию: $(Sh1 "pm get-install-location")"
    } else { Plan "settings put global default_install_location 2" }

    Write-Host "  Приложения Key* не переносятся. Перенести вручную: Настройки -> Приложения -> <приложение> -> Хранилище -> Изменить,"
    Write-Host "  или: adb shell pm move-package <пакет> $uuid. Лаунчер, KeyPhone, KeySMS и KeyClock лучше оставить в телефоне:"
    Write-Host "  если карта не смонтируется, перенесённые приложения пропадут."
}

function Invoke-AdoptStep {
    Step "3. SD-карта как внутренняя память (adoptable storage)"
    $uuid = Get-PrivateUuid
    if ($uuid) {
        Skip "карта уже отформатирована как внутренняя память ($uuid)"
        Complete-Adopt $uuid; return
    }
    $disk = @(Sh "sm list-disks" | Where-Object { $_ -like 'disk:*' }) | Select-Object -First 1
    if (-not $disk) { Skip "SD-карта не найдена (sm list-disks пуст), шаг пропущен"; return }
    $vol = $null
    foreach ($l in (Sh "sm list-volumes all")) {
        $f = $l -split '\s+'
        if ($f.Count -ge 3 -and $f[0] -like 'public:*' -and $f[1] -eq 'mounted') { $vol = $f[2]; break }
    }
    $mnt = $null; $files = 0
    if ($vol) { Write-Host "  карта: $disk, том $vol" } else { Write-Host "  карта: $disk" }
    if ($vol -and $vol -ne 'null') {
        $mnt = "/storage/$vol"
        Write-Host "  $(@(Sh "df $mnt") | Select-Object -Last 1)"
        $files = @(Sh "find $mnt -type f").Count
        Write-Host "  файлов на карте: $files"
        $fsck = @(Sh "ls $mnt" | Where-Object { $_ -match '^FSCK.*\.REC$' })
        if ($fsck.Count -gt 0) { Warn "На карте есть $($fsck.Count) файлов FSCK*.REC — файловая система уже повреждалась. Такая карта ненадёжна как внутренняя память." }
    }
    if (-not $Apply) {
        if ($mnt) { Plan "бэкап карты: adb pull $mnt/ debloat\sdcard_backup\<дата>\" }
        Plan "sm set-force-adoptable true; sm partition $disk private  (КАРТА БУДЕТ СТЁРТА, спросит YES)"
        Plan "pm move-primary-storage <uuid>; settings put global default_install_location 2"
        return
    }
    if ($mnt -and $files -gt 0) {
        $bdir = Join-Path $DebloatDir "sdcard_backup\$Stamp"
        New-Item -ItemType Directory -Force -Path $bdir | Out-Null
        Write-Host "  бэкап карты в $bdir ..."
        & $AdbExe -s $Serial pull "$mnt/" $bdir
        if ($LASTEXITCODE -ne 0) { Fail "бэкап карты не удался, форматирование отменено"; return }
        Ok "бэкап карты: $bdir"
    }
    if (-not $YesWipeSd) {
        $ans = Read-Host "  Карта $disk будет СТЁРТА и станет внутренней памятью. Введите YES для продолжения"
        if ($ans -cne 'YES') { Skip "форматирование карты отменено пользователем"; return }
    }
    Sh "sm set-force-adoptable true" | Out-Null
    Write-Host "  форматирую (обычно 15-60 с, команда ничего не выводит)..."
    Sh "sm partition $disk private" | Out-Null
    $uuid = $null
    for ($i = 0; $i -lt 60; $i++) {
        $uuid = Get-PrivateUuid; if ($uuid) { break }
        Start-Sleep -Seconds 2
    }
    if (-not $uuid) { Fail "карта не появилась как private-том за 2 минуты; проверьте: adb shell sm list-volumes all"; return }
    Ok "карта отформатирована как внутренняя память ($uuid)"
    Complete-Adopt $uuid
}

# ================================================================ запуск
if ($Install) { Invoke-InstallStep }
if ($Debloat) { Invoke-DebloatStep }
if ($AdoptSd) { Invoke-AdoptStep }

# Перезагрузка: приложения перечитывают цвет, система — роли и удалённые пакеты, карта монтируется как обычно.
if ($Apply -and -not $NoReboot) {
    Step "Перезагрузка"
    Write-Host "  перезагружаю телефон..."
    Adb @('reboot') | Out-Null
    Start-Sleep -Seconds 5
    & $AdbExe -s $Serial wait-for-device
    $booted = $false
    for ($i = 0; $i -lt 90; $i++) {
        if ((Sh1 "getprop sys.boot_completed") -eq '1') { $booted = $true; break }
        Start-Sleep -Seconds 2
    }
    if ($booted) { Start-Sleep -Seconds 5; Ok "телефон перезагружен" }
    else { Fail "телефон не загрузился за 3 минуты (adb видит его, но sys.boot_completed не 1)" }
} elseif (-not $Apply -and -not $NoReboot) {
    Write-Host ""; Plan "перезагрузить телефон (отключить: -NoReboot)"
}

Step "Проверки"
foreach ($p in @('com.android.dialer', 'com.android.mms', 'com.android.phone', 'com.android.systemui')) {
    if (-not (Test-Installed $p)) { Warn "НЕТ системного пакета $p" }
}
$ime = Sh1 "settings get secure default_input_method"
Write-Host "  клавиатура: $ime"
$imePkg = ($ime -split '/')[0]
if (-not (Test-Installed $imePkg)) { Warn "пакета клавиатуры $imePkg нет — текст набрать нельзя (adb shell ime set $ImeId)" }
Write-Host "  звонилка: $(Sh1 "telecom get-default-dialer") · SMS: $(Sh1 "settings get secure sms_default_application")"
Write-Host "  установка: $(Sh1 "pm get-install-location")"
$c = Sh1 "settings get global $ColorKey"
if ($c -match '^[0-7]$') { Write-Host "  цвет приложений: $($ColorNames[[int]$c])" }
$mk = @((Sh1 "settings get global mouse_support_list") -split ',' | Where-Object { $_ -match '^io\.github\.key' })
if ($mk.Count -gt 0) { Warn "в режиме мыши: $($mk -join ' ')" }
if ((Test-Installed 'com.coooie.ime.t9ime') -and -not (@(Sh "pm list packages com.sprd") -match '^package:com\.sprd')) {
    Warn "нет ни одного пакета com.sprd*: T9-клавиатура будет показывать «Nikie soft envirnment error 2» (поставьте apk\T9Support.apk)"
}
Sh "dumpsys meminfo" | Where-Object { $_ -match 'Total RAM|Free RAM' } | ForEach-Object { Write-Host "  $($_.Trim())" }
Sh "df" | Where-Object { $_ -match 'emulated|expand' -and $_ -notmatch 'Permission denied' } | ForEach-Object { Write-Host "  $($_.Trim())" }

if ($Apply -and $NoReboot -and $Install -and (Test-Installed $LauncherPkg)) {
    # Без перезагрузки — перезапуск лаунчера: прошивка заново решает про курсор при смене пакета наверху.
    Sh "am force-stop $LauncherPkg" | Out-Null
    Sh "am start -n $LauncherPkg/.LauncherActivity" | Out-Null
}
if ($Apply -and (Test-Installed 'com.qiku.android.launcher2')) {
    Warn "стоковый лаунчер ещё стоит: при нажатии «домой» выберите KeyLauncher -> Всегда"
}

Step "Итог"
Write-Host "  сделано: $($RDone.Count) · пропущено: $($RSkip.Count) · ошибок: $($RFail.Count)"
if ($RFail.Count -gt 0) {
    foreach ($f in $RFail) { Write-Host "  x $f" -ForegroundColor Red }
    Stop-Log
    exit 1
}
Stop-Log
exit 0
