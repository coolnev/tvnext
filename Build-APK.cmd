@echo off
cd /d "%~dp0"
copy /b /y TVNext-EN-RU-1132.apk.001+TVNext-EN-RU-1132.apk.002 TVNext-EN-RU-1132.apk >nul || goto failed
powershell -NoProfile -Command "if ((Get-FileHash -LiteralPath 'TVNext-EN-RU-1132.apk' -Algorithm SHA256).Hash -ne 'a186d68ce59c102fbb2b3970baa402bc44e8bf7f6f42b814f032186e1e1db5ba') {exit 1}" || goto failed
echo TVNext-EN-RU-1132.apk ready. SHA256 OK.
pause
exit /b 0
:failed
echo Assembly or verification failed. Please extract all files before running this script.
pause
exit /b 1
