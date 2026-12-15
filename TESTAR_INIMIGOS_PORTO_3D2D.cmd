@echo off
setlocal
rem Senu 3D+2D x inimigos comuns do porto 3D+2D: laboratorio isolado (sem jornada/save).
set "SENU_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_GODOT%" set "SENU_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_GODOT%" (
  echo Nao encontrei o Godot 4.7.2. Consulte docs\PERSONAGENS_3D2D.md.
  pause
  exit /b 1
)
if not exist "%~dp0qa\personagens_3d2d\inimigos" mkdir "%~dp0qa\personagens_3d2d\inimigos"
"%SENU_GODOT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\personagens_3d2d\inimigos\startup.log" 2>&1
if errorlevel 1 exit /b 1
start "Senu x inimigos do porto 3D+2D" "%SENU_GODOT%" --path "%~dp0." res://scenes/art/personagens_3d2d/duelo_porto.tscn -- --qa
