@echo off
cd /d "%~dp0"
copy /b /y TVNext-EN-RU-1130.apk.001+TVNext-EN-RU-1130.apk.002 TVNext-EN-RU-1130.apk >nul || goto failed
powershell -NoProfile -Command "if ((Get-FileHash -LiteralPath 'TVNext-EN-RU-1130.apk' -Algorithm SHA256).Hash -ne '0e20123aff4fd3a8f9d29b2422a6f49dad6a90cccaaa132b142c7c49e35dc5f8') {exit 1}" || goto failed
echo TVNext-EN-RU-1130.apk ready. SHA256 OK.
pause
exit /b 0
:failed
echo Assembly or verification failed. Please extract all files before running this script.
pause
exit /b 1
