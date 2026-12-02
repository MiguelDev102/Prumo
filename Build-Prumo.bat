@echo off
setlocal
cd /d "%~dp0"
echo.
echo Prumo - compilador
echo ==================
echo.
where powershell.exe >nul 2>nul
if errorlevel 1 (
  echo Windows PowerShell nao foi encontrado.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" -InstallToDocuments
if errorlevel 1 (
  echo.
  echo A compilacao falhou. Leia a mensagem acima.
  pause
  exit /b 1
)
echo.
echo Concluido.
pause
