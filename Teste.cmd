@echo off
setlocal
rem Runs every game/tests/test_*.gd suite (auto-discovered). Optional: Teste.cmd --only=structure
set "GAME_ENGINE=%~dp0.tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GAME_ENGINE%" (
  echo Motorul Godot 4.7.2 nu a fost gasit in .tools\godot.
  exit /b 1
)
"%GAME_ENGINE%" --headless --path "%~dp0." --script res://game/tests/run_all.gd -- %*
exit /b %errorlevel%
