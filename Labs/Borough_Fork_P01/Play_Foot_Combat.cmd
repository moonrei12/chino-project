@echo off
cd /d "%~dp0"
start "" "D:\work space\Godot_v4.8\Godot_v4.8-stable_win64.exe" --path . --windowed --resolution 1920x1080 --log-file _qa/p60_play.log -- fleet_streets foot_combat
