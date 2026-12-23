@echo off
setlocal
cd /d "%~dp0"
set "godot=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
if defined GODOT_BIN set "godot=%GODOT_BIN%"
if not exist "%godot%" (
    echo Set GODOT_BIN to your Godot 4.8 console executable first.
    pause
    exit /b 1
)
node -e "process.exit(require('node:zlib').crc32 ? 0 : 1)" >nul 2>&1
if errorlevel 1 (
    echo Node.js 22 or newer is needed for terrain drawing.
    pause
    exit /b 1
)
if not exist ".godot\imported" "%godot%" --headless --import
"%godot%" --resolution 1360x800 --script res://tools/map_studio.gd
if errorlevel 1 pause
