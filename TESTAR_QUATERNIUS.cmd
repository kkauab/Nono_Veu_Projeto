@echo off
setlocal
set "RANGER_LAB=%~dp0build\quaternius_fantasy_v1\Ranger_Laboratorio.exe"
if exist "%RANGER_LAB%" (
  start "Quaternius Ranger - Teste de visual" /D "%~dp0build\quaternius_fantasy_v1" "%RANGER_LAB%"
  exit /b 0
)
set "RANGER_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%RANGER_GODOT%" set "RANGER_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%RANGER_GODOT%" (
  echo Nao encontrei o laboratorio nem o Godot. Consulte docs\QUATERNIUS_FANTASY_TESTE.md.
  pause
  exit /b 1
)
if not exist "%~dp0qa\quaternius_fantasy_v1" mkdir "%~dp0qa\quaternius_fantasy_v1"
"%RANGER_GODOT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\quaternius_fantasy_v1\startup.log" 2>&1
if errorlevel 1 exit /b 1
start "Quaternius Ranger - Teste de visual" "%RANGER_GODOT%" --path "%~dp0." res://scenes/art/quaternius_fantasy_v1/demo.tscn -- --qa
