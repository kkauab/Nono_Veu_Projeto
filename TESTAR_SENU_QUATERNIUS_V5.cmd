@echo off
setlocal
set "SENU_QUATERNIUS_LAB=%~dp0build\senu_quaternius_v5\Senu_Quaternius.exe"
if exist "%SENU_QUATERNIUS_LAB%" (
  start "Senu - Capa e combate corporal" /D "%~dp0build\senu_quaternius_v5" "%SENU_QUATERNIUS_LAB%"
  exit /b 0
)
set "SENU_QUATERNIUS_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_QUATERNIUS_GODOT%" set "SENU_QUATERNIUS_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_QUATERNIUS_GODOT%" (
  echo Nao encontrei o laboratorio nem o Godot. Consulte docs\SENU_QUATERNIUS_V5.md.
  pause
  exit /b 1
)
if not exist "%~dp0qa\senu_quaternius_v5" mkdir "%~dp0qa\senu_quaternius_v5"
"%SENU_QUATERNIUS_GODOT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\senu_quaternius_v5\startup.log" 2>&1
if errorlevel 1 exit /b 1
start "Senu - Capa e combate corporal" "%SENU_QUATERNIUS_GODOT%" --path "%~dp0." res://scenes/art/senu_quaternius_v5/demo.tscn -- --qa
