@echo off
cd /d "%~dp0"
copy /b /y TVNext-EN-RU-1131.apk.001+TVNext-EN-RU-1131.apk.002 TVNext-EN-RU-1131.apk >nul || goto failed
powershell -NoProfile -Command "if ((Get-FileHash -LiteralPath 'TVNext-EN-RU-1131.apk' -Algorithm SHA256).Hash -ne '3651bac4af77fcdfcd578c9e6d648f2bd13e18822d9b0b14ffeb5fac21cce10c') {exit 1}" || goto failed
echo TVNext-EN-RU-1131.apk ready. SHA256 OK.
pause
exit /b 0
:failed
echo Assembly or verification failed. Please extract all files before running this script.
pause
exit /b 1
