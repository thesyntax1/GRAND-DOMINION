@echo off
setlocal
cd /d "%~dp0"
if not exist "%~dp0GRAND-DOMINION.exe" (
  echo Oyun calistiricisi henuz yuklenmedi. Once KUR-VE-OYNA.cmd dosyasini ac.
  pause
  exit /b 1
)
if not exist "%~dp0GRAND-DOMINION.pck" (
  echo Oyun paketi eksik. ZIP dosyasini yeniden tamamen ac.
  pause
  exit /b 1
)
start "" "%~dp0GRAND-DOMINION.exe" --main-pack "%~dp0GRAND-DOMINION.pck"
