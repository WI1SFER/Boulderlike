@echo off
rem Build the Linux port (ANSI terminal) inside WSL:  build\linux\boulder_term
rem The project path inside WSL is detected automatically (wslpath), so the
rem project may live in any folder on any drive.
rem To pick a non-default Ubuntu distribution: set BOULDER_WSL_DISTRO=Ubuntu-24.04
setlocal EnableExtensions
cd /d "%~dp0"
call "%~dp0tools\env.bat"
call "%~dp0tools\wslenv.bat"
if errorlevel 1 (
    echo [FAIL] Cannot build the Linux port: WSL with Ubuntu is not available.
    exit /b 1
)

echo [i] WSL distribution: %WSL_DISTRO%
echo [i] Project path in WSL: %WSL_ROOT%
rem Feed the script through tr: a Git for Windows checkout with autocrlf=true
rem may give build-linux.sh CRLF line endings, which bash rejects (pipefail).
wsl -d %WSL_DISTRO% -- bash -lc "cd '%WSL_ROOT%' && tr -d '\r' < build-linux.sh | bash"
if errorlevel 1 (
    echo.
    echo [FAIL] Linux build failed.
    exit /b 1
)
if not exist "%BOULDER_ROOT%\build\linux\boulder_term" (
    echo [FAIL] Expected file is missing: build\linux\boulder_term
    exit /b 1
)
echo.
echo [OK] Linux build: build\linux\boulder_term
exit /b 0
