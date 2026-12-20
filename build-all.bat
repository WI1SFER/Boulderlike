@echo off
rem Build all three platforms from source, then verify the results.
rem   1. Windows (Win32 + GDI)      -> build\win32\boulder.exe
rem   2. Linux   (ANSI terminal)    -> build\linux\boulder_term   (via WSL Ubuntu)
rem   3. Web     (WASM + Canvas 2D) -> build\wasm\boulder.html    (via Emscripten)
rem Missing environments do not stop the other builds: each step reports what
rem is missing and the summary at the end shows what was built and verified.
setlocal EnableExtensions
cd /d "%~dp0"
call "%~dp0tools\env.bat"

set "FAILED=0"
set "BUILT=0"

echo ============================================================
echo  Boulderlike: building all platforms from source
echo  Project root: %BOULDER_ROOT%
echo ============================================================
echo.
echo --- [1/3] Windows: Win32 + GDI ---
call "%~dp0build.bat"
if errorlevel 1 (
    echo [FAIL] Windows build did not complete.
    set /a FAILED+=1
) else (
    set /a BUILT+=1
)

echo.
echo --- [2/3] Linux: ANSI terminal (WSL) ---
call "%~dp0build-linux.bat"
if errorlevel 1 (
    echo [FAIL] Linux build did not complete.
    set /a FAILED+=1
) else (
    set /a BUILT+=1
)

echo.
echo --- [3/3] Web: WebAssembly + Canvas 2D (Emscripten) ---
call "%~dp0build-wasm.bat"
if errorlevel 1 (
    echo [FAIL] Web build did not complete.
    set /a FAILED+=1
) else (
    set /a BUILT+=1
)

echo.
echo ============================================================
echo  Verification of the built artifacts
echo ============================================================
call "%~dp0tools\verify.bat"
if errorlevel 1 (
    echo [FAIL] Verification failed.
    set /a FAILED+=1
)

echo.
echo ============================================================
echo  Summary
echo ============================================================
if exist "build\win32\boulder.exe"  echo   Windows: build\win32\boulder.exe
if exist "build\linux\boulder_term" echo   Linux:   build\linux\boulder_term
if exist "build\wasm\boulder.html"  echo   Web:     build\wasm\boulder.html
echo.
if "%FAILED%"=="0" (
    echo [OK] Built %BUILT%/3 platforms, all checks passed.
    exit /b 0
)
echo [FAIL] Completed builds: %BUILT%/3, failed steps: %FAILED%.
echo        See the messages above for the missing tools or errors.
exit /b 1
