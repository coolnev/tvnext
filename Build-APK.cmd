@echo off
cd /d "%~dp0"
copy /b /y TVNext-EN-RU-1135.apk.001+TVNext-EN-RU-1135.apk.002 TVNext-EN-RU-1135.apk >nul || goto failed
powershell -NoProfile -Command "if ((Get-FileHash -LiteralPath 'TVNext-EN-RU-1135.apk' -Algorithm SHA256).Hash -ne '16d6d3210235bc242c83e4dcd9b191aa340b89681939c85ba5e0dd1098759a53') {exit 1}" || goto failed
echo TVNext-EN-RU-1135.apk ready. SHA256 OK.
pause
exit /b 0
:failed
echo Assembly or verification failed. Please extract all files before running this script.
pause
exit /b 1
