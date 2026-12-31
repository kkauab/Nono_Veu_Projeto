@echo off
setlocal
set "CASAVIDA_GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe"
if not exist "%CASAVIDA_GODOT%" set "CASAVIDA_GODOT=A:\Ferramentas\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%CASAVIDA_GODOT%" (
 echo Godot 4.7.2 nao encontrado.
 pause
 exit /b 1
)
set "CASAVIDA_IMPORT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%CASAVIDA_IMPORT%" set "CASAVIDA_IMPORT=%CASAVIDA_GODOT%"
if not exist "%~dp0qa" mkdir "%~dp0qa"
echo Preparando a Casa da Vida. O progresso de teste fica separado da jornada.
"%CASAVIDA_IMPORT%" --headless --editor --path "%~dp0." --import --quit > "%~dp0qa\casa_da_vida_startup_import.log" 2>&1
if errorlevel 1 (
 echo Falha ao preparar recursos. Consulte qa\casa_da_vida_startup_import.log.
 pause
 exit /b 1
)
start "O Nono Veu - Casa da Vida" /D "%~dp0" "%CASAVIDA_GODOT%" --path "%~dp0." --script tests/life_house_playtest.gd -- --qa
