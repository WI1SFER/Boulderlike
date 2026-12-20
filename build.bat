@echo off
rem Build the Windows port (Win32 + GDI).
rem Result: build\win32\boulder.exe  and  build\win32\boulder_null.exe (headless checks)
setlocal EnableExtensions
cd /d "%~dp0"
call "%~dp0tools\env.bat"

set "MISSING=0"
where gcc   >nul 2>&1 || call :missing gcc
where cmake >nul 2>&1 || call :missing cmake
where ninja >nul 2>&1 || call :missing ninja
if "%MISSING%"=="1" goto :fail_tools

if defined BOULDER_PYTHON (
    echo [i] Python 3 found: assets are regenerated from game\ at build time
) else (
    echo [!!] Python 3 not found: prebuilt core\assets.c is used as is
)

cmake -S . -B build\win32 -G Ninja -DCMAKE_BUILD_TYPE=Release
if errorlevel 1 goto :fail_hint
cmake --build build\win32
if errorlevel 1 goto :fail

if not exist "build\win32\boulder.exe" goto :fail_file
if not exist "build\win32\boulder_null.exe" goto :fail_file

echo.
echo [OK] Windows build: build\win32\boulder.exe
echo      headless checks:  build\win32\boulder_null.exe --check
echo                        build\win32\boulder_null.exe --sim 5
exit /b 0

:missing
if "%1"=="gcc" (
    echo [!!] gcc not found. Install MinGW-w64 with WinGet:
    echo        winget install --id BrechtSanders.WinLibs.POSIX.UCRT -e
    echo      Then open a new terminal.
)
if "%1"=="cmake" (
    echo [!!] cmake not found. Install CMake:
    echo        winget install --id Kitware.CMake -e
)
if "%1"=="ninja" (
    echo [!!] ninja not found. Install Ninja:
    echo        winget install --id Ninja-build.Ninja -e
)
set "MISSING=1"
exit /b 0

:fail_tools
echo.
echo [FAIL] Required tools are missing. Nothing was built.
exit /b 1

:fail_hint
echo.
echo [FAIL] CMake configure failed.
echo        If build\win32 was created earlier with another compiler or generator,
echo        delete build\win32 and run this script again.
exit /b 1

:fail_file
echo.
echo [FAIL] Build finished but expected files are missing in build\win32.
exit /b 1

:fail
echo.
echo [FAIL] Windows build failed.
exit /b 1
