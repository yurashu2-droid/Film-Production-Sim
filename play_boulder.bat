@echo off
rem Prototype "cut before you get caught": starts on day 2 with the rolling boulder job accepted, plenty of coins.
start "" "%~dp0tools\godot\Godot_v4.7.2-stable_win64.exe" --path "%~dp0godot" -- --debug --day=2 --job=9 %*
