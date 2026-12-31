@echo off
cd /d "%~dp0"
copy /b /y TVNext-EN-RU-1134.apk.001+TVNext-EN-RU-1134.apk.002 TVNext-EN-RU-1134.apk >nul || goto failed
powershell -NoProfile -Command "if ((Get-FileHash -LiteralPath 'TVNext-EN-RU-1134.apk' -Algorithm SHA256).Hash -ne '8aa03da69877d26370e6fc2f89a364900333a86559560ad6cc8e56d892869850') {exit 1}" || goto failed
echo TVNext-EN-RU-1134.apk ready. SHA256 OK.
pause
exit /b 0
:failed
echo Assembly or verification failed. Please extract all files before running this script.
pause
exit /b 1
