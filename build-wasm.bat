@echo off
rem Build the Web port (WebAssembly + Canvas 2D):  build\wasm\boulder.html
rem Requires the Emscripten SDK (emsdk). It is looked up in %EMSDK% and in
rem common locations; set EMSDK=<folder> to point to a custom installation.
setlocal EnableExtensions
cd /d "%~dp0"
call "%~dp0tools\env.bat"

rem --- locate emsdk ---
set "EMSDK_DIR="
if defined EMSDK if exist "%EMSDK%\emsdk_env.bat" set "EMSDK_DIR=%EMSDK%"
for %%P in ("%USERPROFILE%\emsdk" "%USERPROFILE%\emsdk\emsdk" "C:\emsdk" "C:\emsdk\emsdk" "D:\emsdk" "%BOULDER_ROOT%\..\emsdk") do (
    if not defined EMSDK_DIR if exist "%%~fP\emsdk_env.bat" set "EMSDK_DIR=%%~fP"
)
if not defined EMSDK_DIR (
    echo [!!] Emscripten SDK ^(emsdk^) not found.
    echo      Install it once ^(see https://emscripten.org/docs/getting_started/downloads.html^):
    echo        git clone https://github.com/emscripten-core/emsdk.git "%%USERPROFILE%%\emsdk"
    echo        cd /d "%%USERPROFILE%%\emsdk"
    echo        emsdk install latest
    echo        emsdk activate latest
    echo      Then re-run this script, or set EMSDK to the emsdk folder.
    exit /b 1
)
echo [i] emsdk: %EMSDK_DIR%
call "%EMSDK_DIR%\emsdk_env.bat" >nul 2>&1

where emcc >nul 2>&1
if errorlevel 1 (
    echo [!!] emcc not found after emsdk_env.bat. Try: "%EMSDK_DIR%\emsdk.bat activate latest"
    exit /b 1
)

set "MISSING=0"
where cmake >nul 2>&1 || call :missing cmake
where ninja >nul 2>&1 || call :missing ninja
if "%MISSING%"=="1" exit /b 1

call emcmake cmake -S . -B build\wasm -G Ninja -DCMAKE_BUILD_TYPE=Release
if errorlevel 1 goto :fail_hint
cmake --build build\wasm
if errorlevel 1 goto :fail

if not exist "build\wasm\boulder.html" goto :fail_file
if not exist "build\wasm\boulder_null.js" goto :fail_file

echo.
echo [OK] Web build: build\wasm\boulder.html
echo      open the file in a browser, or serve the folder:
echo        cd build\wasm ^&^& python -m http.server 8000
echo        http://localhost:8000/boulder.html
echo      headless checks:  node build\wasm\boulder_null.js --check
echo                        node build\wasm\boulder_null.js --sim 5
exit /b 0

:missing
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

:fail_hint
echo.
echo [FAIL] CMake configure failed.
echo        If build\wasm was created earlier with another compiler or generator,
echo        delete build\wasm and run this script again.
exit /b 1

:fail_file
echo.
echo [FAIL] Build finished but expected files are missing in build\wasm.
exit /b 1

:fail
echo.
echo [FAIL] Web build failed.
exit /b 1
