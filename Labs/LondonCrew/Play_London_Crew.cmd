@echo off
setlocal
if not defined GODOT set "GODOT=godot"
cd /d "%~dp0..\Borough_Fork_P01"
if errorlevel 1 exit /b 1
if not exist "%~dp0tuning.zip" (
  echo Run Prepare.ps1 in Labs\LondonCrew first.
  pause
  exit /b 1
)
start "" "%GODOT%" --path . --windowed --resolution 1600x900 --max-fps 60 --log-file "%~dp0squad_play.log" --script "%~dp0start.gd" -- normal fleet_streets
