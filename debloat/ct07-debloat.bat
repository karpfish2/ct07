@echo off
rem CT07 debloater for Windows: runs ct07-debloat.ps1 even if script execution is disabled.
rem   ct07-debloat.bat            - show the plan only (nothing is changed)
rem   ct07-debloat.bat -Apply     - do everything (install, debloat, SD card, reboot)
rem   More options: see the top of ct07-debloat.ps1 or debloat\README.md
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0ct07-debloat.ps1" %*
set RC=%ERRORLEVEL%
rem Double-clicked (no arguments): keep the window open so the output can be read.
if "%~1"=="" pause
exit /b %RC%
