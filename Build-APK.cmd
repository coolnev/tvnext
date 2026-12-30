@echo off
cd /d "%~dp0"
copy /b /y TVNext-EN-RU-test.apk.001+TVNext-EN-RU-test.apk.002 TVNext-EN-RU-test.apk >nul || goto failed
powershell -NoProfile -Command "if ((Get-FileHash -LiteralPath 'TVNext-EN-RU-test.apk' -Algorithm SHA256).Hash -ne 'D3D10CD08CC41FC53AF3411E6BAD719853A67C06E044282D6D6F33A10D99123E') {exit 1}" || goto failed
echo TVNext-EN-RU-test.apk ready. SHA256 OK.
pause
exit /b 0
:failed
echo Assembly or verification failed. Please extract all files before running this script.
pause
exit /b 1
