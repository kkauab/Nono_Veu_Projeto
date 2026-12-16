@echo off
setlocal
cd /d "%~dp0"
python "%~dp0tools\distribution\build_windows.py" %*
if errorlevel 1 (
  echo.
  echo Nao foi possivel gerar a entrega. Confira o erro acima e os logs em build.
  pause
  exit /b 1
)
echo.
echo O caminho da entrega esta em build\ULTIMA_ENTREGA.txt.
pause
