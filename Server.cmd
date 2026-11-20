@echo off
rem Dedicated Keepfall server: endless 3v3 bot matches that friends join (port 24750 UDP).
rem Players on the same Wi-Fi use JOIN LAN; over the internet they use JOIN IP with your public address
rem (forward UDP port 24750 on the router). Stop with Ctrl+C.
"%~dp0.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "%~dp0." -- --server
