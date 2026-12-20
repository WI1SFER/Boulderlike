@echo off
rem Double-click launcher for the Linux terminal port inside WSL Ubuntu.
rem Builds nothing: run build-all.bat first.
setlocal EnableExtensions
cd /d "%~dp0"
call "%~dp0tools\env.bat"
call "%~dp0tools\wslenv.bat"
if errorlevel 1 (
    echo.
    echo [FAIL] WSL with Ubuntu is not available.
    pause
    exit /b 1
)
if not exist "%BOULDER_ROOT%\build\linux\boulder_term" (
    echo [!!] build\linux\boulder_term is not built yet.
    echo      Run build-all.bat or build-linux.bat first.
    pause
    exit /b 1
)
echo Starting Boulderlike (Linux terminal port) in WSL %WSL_DISTRO%...
echo Arrows / WASD (RU layout ok): move, Space: pause, R: restart, Enter: next level, Esc/Q: exit.
wsl -d %WSL_DISTRO% -- bash -lc "cd '%WSL_ROOT%/build/linux' && ./boulder_term"
if errorlevel 1 (
    echo.
    echo [FAIL] boulder_term exited with an error.
    pause
)
exit /b 0
