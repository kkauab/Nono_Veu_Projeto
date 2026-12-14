@echo off
setlocal
rem Senu 3D+2D v1: laboratorio isolado (sem jornada/save). Esquerda = Senu atual, direita = Senu novo.
set "SENU_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_GODOT%" set "SENU_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_GODOT%" (
  echo Nao encontrei o Godot 4.7.2. Consulte docs\SENU_3D2D_V1.md.
  pause
  exit /b 1
)
if not exist "%~dp0qa\senu_3d2d_v1" mkdir "%~dp0qa\senu_3d2d_v1"
"%SENU_GODOT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\senu_3d2d_v1\startup.log" 2>&1
if errorlevel 1 exit /b 1
start "Senu 3D+2D v1" "%SENU_GODOT%" --path "%~dp0." res://scenes/art/senu_3d2d_v1/lab.tscn -- --qa
