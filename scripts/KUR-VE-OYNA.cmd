@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows-bootstrap.ps1"
if errorlevel 1 (
  echo.
  echo Kurulum basarisiz. Internet baglantini kontrol et veya paketi yeniden indir.
  pause
  exit /b 1
)
