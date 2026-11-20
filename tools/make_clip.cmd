@echo off
rem Records a spectated bot match and turns it into an MP4 clip (needs ffmpeg).
rem Usage: tools\make_clip.cmd [seconds] [seed] [follow-id] [skip-seconds] [watch-cell-x]
setlocal
set "ROOT=%~dp0.."
set "SECONDS=%~1"
if "%SECONDS%"=="" set "SECONDS=30"
set "SEED=%~2"
if "%SEED%"=="" set "SEED=CLIP"
set "FOLLOW=%~3"
if "%FOLLOW%"=="" set "FOLLOW=0"
set "SKIP=%~4"
if "%SKIP%"=="" set "SKIP=0"
set "WATCH="
if not "%~5"=="" set "WATCH=--watch=%~5"
set /a START=%SKIP%*30
set "FRAMES=%ROOT%\builds\clip_frames"
if exist "%FRAMES%" rmdir /s /q "%FRAMES%"
"%ROOT%\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --path "%ROOT%" --resolution 1280x720 --fixed-fps 30 -- --spectate --seed=%SEED% --follow=%FOLLOW% --record="%FRAMES%" --seconds=%SECONDS% --skip=%SKIP% %WATCH% --view-height=150 || exit /b 1
ffmpeg -y -loglevel error -framerate 30 -start_number %START% -i "%FRAMES%\f_%%05d.png" -c:v libx264 -pix_fmt yuv420p -crf 20 "%ROOT%\builds\keepfall_clip.mp4" || exit /b 1
echo Clip: builds\keepfall_clip.mp4
