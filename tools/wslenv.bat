@echo off
rem Detects a WSL distribution with Ubuntu and the project path inside WSL.
rem Usage: call "%~dp0tools\wslenv.bat"   (BOULDER_ROOT must be set: call env.bat first)
rem Sets: WSL_DISTRO, WSL_ROOT. Returns errorlevel 1 if WSL/Ubuntu is unavailable.
rem To pick a non-default Ubuntu distribution: set BOULDER_WSL_DISTRO=Ubuntu-24.04
set "WSL_DISTRO="
if defined BOULDER_WSL_DISTRO set "WSL_DISTRO=%BOULDER_WSL_DISTRO%"
if not defined WSL_DISTRO call :detect
if not defined WSL_DISTRO set "WSL_DISTRO=Ubuntu"
set "WSL_ROOT="

where wsl >nul 2>&1
if not "%ERRORLEVEL%"=="0" (
    echo [!!] WSL is not installed. In an elevated PowerShell run:
    echo        wsl --install -d Ubuntu
    echo      then reboot and create a Linux user.
    exit /b 1
)

rem Note: wsl.exe returns -1 for a missing distribution, so "if errorlevel 1"
rem would treat it as success. Compare the exit code with 0 explicitly.
wsl -d %WSL_DISTRO% -- true >nul 2>&1
if not "%ERRORLEVEL%"=="0" (
    echo [!!] WSL distribution "%WSL_DISTRO%" is not available. Installed distributions:
    wsl -l -v
    echo      Install Ubuntu:  wsl --install -d Ubuntu
    echo      If Ubuntu has another name, set BOULDER_WSL_DISTRO to it.
    exit /b 1
)

set "WINROOT=%BOULDER_ROOT:\=/%"
for /f "usebackq delims=" %%P in (`wsl -d %WSL_DISTRO% -- wslpath -a "%WINROOT%" 2^>nul`) do set "WSL_ROOT=%%P"
if not defined WSL_ROOT goto :no_root
if not "%WSL_ROOT:~0,1%"=="/" goto :no_root
exit /b 0

:no_root
set "WSL_ROOT="
echo [!!] Cannot map "%BOULDER_ROOT%" to a WSL path.
exit /b 1

:detect
for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "wsl -l -q | ForEach-Object { ($_ -replace '\x00','').Trim() } | Where-Object { $_ -like 'Ubuntu*' } | Select-Object -First 1" 2^>nul`) do set "WSL_DISTRO=%%D"
exit /b 0
