@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build_android.ps1"
set "result=%ERRORLEVEL%"
pause
exit /b %result%
