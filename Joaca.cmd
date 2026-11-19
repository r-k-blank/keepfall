@echo off
setlocal
set "GAME_ENGINE=%~dp0.tools\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GAME_ENGINE%" (
  echo Deschide project.godot cu Godot 4.7.2 sau seteaza calea motorului in Joaca.cmd.
  pause
  exit /b 1
)
start "Piatra si Apele" "%GAME_ENGINE%" --path "%~dp0."
