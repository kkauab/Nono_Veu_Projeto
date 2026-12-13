@echo off
setlocal
set "SPEAR_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe"
if not exist "%SPEAR_GODOT%" set "SPEAR_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%SPEAR_GODOT%" (
 echo Godot 4.7.2 nao encontrado.
 pause
 exit /b 1
)
set "SPEAR_IMPORT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SPEAR_IMPORT%" set "SPEAR_IMPORT=%SPEAR_GODOT%"
if not exist "%~dp0qa" mkdir "%~dp0qa"
echo Preparando a Chave-Lanca. O progresso de teste fica separado da jornada.
"%SPEAR_IMPORT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\spear_startup_import.log" 2>&1
if errorlevel 1 (
 echo Falha ao preparar os recursos. Consulte qa\spear_startup_import.log.
 pause
 exit /b 1
)
start "O Nono Veu - Chave-Lanca" /D "%~dp0" "%SPEAR_GODOT%" --path "%~dp0." --script tests/key_spear_playtest.gd -- --qa
