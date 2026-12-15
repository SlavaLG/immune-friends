@echo off
cd /d "%~dp0"
node build-web.mjs
if errorlevel 1 exit /b 1
pause
