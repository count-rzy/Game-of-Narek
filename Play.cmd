@echo off
setlocal
set "GODOT_BIN=%~dp0.local\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_BIN%" (
    echo Place Godot 4.8 Standard in .local\godot or import project\project.godot in the editor.
    pause
    exit /b 1
)
start "" "%GODOT_BIN%" --path "%~dp0project"
