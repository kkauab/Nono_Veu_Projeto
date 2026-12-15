@echo off
setlocal
set "ARENA=%~dp0build\arena_3d\Arena_3D.exe"
if exist "%ARENA%" (
  start "O Nono Veu - Arena 3D" /D "%~dp0build\arena_3d" "%ARENA%"
  exit /b 0
)
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT%" set "GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT%" (
  echo Nao encontrei o executavel da arena nem o Godot. Consulte docs\ARENA_3D.md.
  pause
  exit /b 1
)
start "O Nono Veu - Arena 3D" "%GODOT%" --path "%~dp0." res://scenes/art/arena_3d/demo.tscn -- --qa
