@echo off
setlocal
set "CATACUMBAS_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe"
if not exist "%CATACUMBAS_GODOT%" set "CATACUMBAS_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%CATACUMBAS_GODOT%" (
 echo Godot 4.7.2 nao encontrado.
 pause
 exit /b 1
)
set "CATACUMBAS_IMPORT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%CATACUMBAS_IMPORT%" set "CATACUMBAS_IMPORT=%CATACUMBAS_GODOT%"
if not exist "%~dp0qa" mkdir "%~dp0qa"
echo Preparando as Catacumbas do Eco. O progresso de teste fica separado da jornada.
"%CATACUMBAS_IMPORT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\catacumbas_startup_import.log" 2>&1
if errorlevel 1 (
 echo Falha ao preparar recursos. Consulte qa\catacumbas_startup_import.log.
 pause
 exit /b 1
)
start "O Nono Veu - Catacumbas" /D "%~dp0" "%CATACUMBAS_GODOT%" --path "%~dp0." --script tests/catacombs_playtest.gd -- --qa
