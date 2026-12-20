@echo off
rem Shared environment for the build scripts. ASCII only: cmd.exe codepages vary.
rem Usage: call "%~dp0tools\env.bat"
rem Variables left in the caller scope (no setlocal here):
rem   BOULDER_ROOT   - absolute project root
rem   BOULDER_MINGW  - MinGW-w64 bin directory found via WinGet (or empty)
rem   BOULDER_PYTHON - "python" or "py -3" (or empty)
rem PATH is extended with the found tools.

for %%I in ("%~dp0..") do set "BOULDER_ROOT=%%~fI"

rem --- MinGW-w64 (gcc; WinLibs also ships cmake and ninja) ---
set "BOULDER_MINGW="
where gcc >nul 2>&1
if errorlevel 1 (
    for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\BrechtSanders.WinLibs.POSIX.UCRT_*") do (
        if exist "%%D\mingw64\bin\gcc.exe" set "BOULDER_MINGW=%%D\mingw64\bin"
    )
)
if defined BOULDER_MINGW set "PATH=%BOULDER_MINGW%;%PATH%"

rem --- Python 3 (only needed to regenerate assets from game\) ---
set "BOULDER_PYTHON="
python -c "import sys; sys.exit(0 if sys.version_info[0] == 3 else 1)" >nul 2>&1
if not errorlevel 1 set "BOULDER_PYTHON=python"
if not defined BOULDER_PYTHON (
    py -3 -c "import sys" >nul 2>&1
    if not errorlevel 1 set "BOULDER_PYTHON=py -3"
)
exit /b 0
