@echo off
if not defined GODOT set "GODOT=godot"
set "ENGINE=%GODOT%"
start "" "%ENGINE%" --path "%~dp0." --windowed --max-fps 60 -- --crowd-demo
