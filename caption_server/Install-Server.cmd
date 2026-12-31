@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-Server.ps1"
if errorlevel 1 echo Installation not completed. Read the message above.
pause
