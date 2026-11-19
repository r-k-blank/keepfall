@echo off
setlocal
set "GAME_ENGINE=%~dp0.tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GAME_ENGINE%" (
  echo Motorul Godot 4.7.2 nu a fost gasit in .tools\godot.
  exit /b 1
)
for %%T in (test_world test_hydraulics test_integration test_touch_gui test_motion test_generation_v3 test_world_metadata_v3 test_animation_v3 test_roles_hud test_combat_v3 test_persistence_v3 test_cave_detail test_revision_v4 test_platform_drop_v5 test_drop_hud_v5 test_frame_motion_v5 test_character_cache_v5 test_run_animation_v6 test_expedition_v7 test_expedition_integration_v7) do (
  "%GAME_ENGINE%" --headless --path "%~dp0." --script "res://game/tests/%%T.gd"
  if errorlevel 1 exit /b 1
)
echo Toate verificarile au trecut.
