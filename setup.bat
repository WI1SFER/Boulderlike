@echo off
rem One-click Boulderlike setup for Windows.
rem Installs only the missing components (Git, Python 3, WinLibs,
rem Emscripten SDK, WSL Ubuntu) and builds all platforms from source.
rem Run from the repository root: double-click setup.bat or type setup.bat
rem Run as a regular user: the script asks for admin rights only to install WSL.
setlocal EnableExtensions
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup.ps1" %*
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
    echo.
    echo [FAIL] Setup exited with code %RC%.
    pause
)
exit /b %RC%
