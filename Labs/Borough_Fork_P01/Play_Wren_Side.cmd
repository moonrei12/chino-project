@echo off
cd /d "%~dp0"
start "" "D:\work space\Godot_v4.8\Godot_v4.8-stable_win64.exe" --path . --windowed --resolution 1920x1080 --log-file _qa/p34_side_play.log -- wren_side
