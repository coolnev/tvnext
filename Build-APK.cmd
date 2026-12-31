@echo off
cd /d "%~dp0"
copy /b /y TVNext-EN-RU-1133.apk.001+TVNext-EN-RU-1133.apk.002 TVNext-EN-RU-1133.apk >nul || goto failed
powershell -NoProfile -Command "if ((Get-FileHash -LiteralPath 'TVNext-EN-RU-1133.apk' -Algorithm SHA256).Hash -ne '787249ee12bade603813af4995a2ea4fd8b986e57f7e1cbc25e07685d26f50b0') {exit 1}" || goto failed
echo TVNext-EN-RU-1133.apk ready. SHA256 OK.
pause
exit /b 0
:failed
echo Assembly or verification failed. Please extract all files before running this script.
pause
exit /b 1
