@echo off
setlocal
cd /d "%~dp0"
set "godot=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if defined GODOT_BIN set "godot=%GODOT_BIN%"
if not exist "%godot%" (
    echo Set GODOT_BIN to the Godot 4.8 executable first.
    pause
    exit /b 1
)
if not exist ".godot\imported" "%godot%" --headless --import
set "APPDATA=%~dp0.godot\touch-profile"
if not exist "%APPDATA%" mkdir "%APPDATA%"
start "" "%godot%" --path . -- --touch-preview
