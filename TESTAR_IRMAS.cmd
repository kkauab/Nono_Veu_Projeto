@echo off
setlocal
set "IRMAS_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe"
if not exist "%IRMAS_GODOT%" set "IRMAS_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%IRMAS_GODOT%" (
 echo Godot 4.7.2 nao encontrado.
 pause
 exit /b 1
)
set "IRMAS_IMPORT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%IRMAS_IMPORT%" set "IRMAS_IMPORT=%IRMAS_GODOT%"
if not exist "%~dp0qa" mkdir "%~dp0qa"
echo Preparando as Irmas do Eco. O progresso de teste fica separado da jornada.
"%IRMAS_IMPORT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\irmas_startup_import.log" 2>&1
if errorlevel 1 (
 echo Falha ao preparar recursos. Consulte qa\irmas_startup_import.log.
 pause
 exit /b 1
)
start "O Nono Veu - Irmas do Eco" /D "%~dp0" "%IRMAS_GODOT%" --path "%~dp0." --script tests/sisters_playtest.gd -- --qa
