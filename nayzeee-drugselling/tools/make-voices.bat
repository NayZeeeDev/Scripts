@echo off
setlocal
cd /d "%~dp0.."
where node >nul 2>nul || (echo Install Node.js 18 or newer from nodejs.org first. & pause & exit /b 1)
echo Your key is used for this run only. It is not saved anywhere.
set /p FISH_API_KEY=Paste your Fish Audio API key and press Enter: 
node tools\fish-voices.js
echo.
node tools\fish-voices.js --check
pause
