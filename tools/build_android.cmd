@echo off
setlocal
rem Regenerates art, imports, runs the tests and exports the debug-signed APK.
set "ROOT=%~dp0.."
set "GAME_ENGINE=%ROOT%\.tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GAME_ENGINE%" (
  echo Motorul Godot 4.7.2 nu a fost gasit in .tools\godot.
  exit /b 1
)
python "%ROOT%\tools\pixelforge\build.py" || exit /b 1
"%GAME_ENGINE%" --headless --path "%ROOT%" --import
"%GAME_ENGINE%" --headless --path "%ROOT%" --script res://game/tests/run_all.gd || exit /b 1
"%GAME_ENGINE%" --headless --path "%ROOT%" --export-debug "Android" builds/keepfall-0.1.0.apk || exit /b 1
echo APK: builds\keepfall-0.1.0.apk
