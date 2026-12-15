@echo off
setlocal
set "SENU_LAB=%~dp0build\senu_hibrido_v3\Senu_Laboratorio.exe"
if exist "%SENU_LAB%" (
  start "Senu - Laboratorio A B C" /D "%~dp0build\senu_hibrido_v3" "%SENU_LAB%"
  exit /b 0
)
set "SENU_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_GODOT%" set "SENU_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SENU_GODOT%" (
  echo Nao encontrei o executavel do laboratorio nem o Godot. Consulte docs\SENU_HIBRIDO_V3.md.
  pause
  exit /b 1
)
if not exist "%~dp0qa\senu_hibrido_v3" mkdir "%~dp0qa\senu_hibrido_v3"
"%SENU_GODOT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\senu_hibrido_v3\startup.log" 2>&1
if errorlevel 1 exit /b 1
start "Senu - Laboratorio A B C" "%SENU_GODOT%" --path "%~dp0." res://scenes/art/senu_hibrido_v3/demo.tscn -- --qa
