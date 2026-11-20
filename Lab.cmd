@echo off
rem Simulation lab: all-bot Conquest matches, balance and stuck-bot report.
rem Example: Lab.cmd --matches=20 --difficulty=2 --strict
"%~dp0.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "%~dp0." --script res://game/tests/lab.gd -- %*
exit /b %errorlevel%
