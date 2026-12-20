@echo off
rem Functional verification of the built artifacts using the headless core:
rem   --check   all levels are solvable (diamonds and exit reachable)
rem   --sim 5   deterministic simulation, expected crc=8020385e
rem The checks are executed from inside the build directories: the null port
rem writes frame.raw to the current directory, so the project root stays clean.
rem Usage: tools\verify.bat   (or run build-all.bat, which calls it)
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0.."
call "%~dp0env.bat"

set "EXPECTED_CRC=8020385e"
set "FAILED=0"
set "SIMFILE=%TEMP%\boulder_verify_%RANDOM%.txt"

echo === Windows (x86-64) ===
call :run_local "build\win32" "boulder_null.exe" "Windows"
if errorlevel 1 set /a FAILED+=1

echo.
echo === Linux (x86-64, WSL) ===
call :run_wsl "Linux" "build/linux" "boulder_null"
if errorlevel 1 set /a FAILED+=1

echo.
echo === Web (wasm32, Node.js) ===
call :run_wasm "Web"
if errorlevel 1 set /a FAILED+=1

if exist "%SIMFILE%" del "%SIMFILE%" >nul 2>&1
echo.
if "%FAILED%"=="0" (
    echo [OK] All executed checks passed. Expected crc=%EXPECTED_CRC%.
    exit /b 0
)
echo [FAIL] Failed check groups: %FAILED%
exit /b 1

rem ------------------------------------------------------------------ helpers
:read_sim
rem Reads the first output line of the simulator into SIM (SIM is empty on error).
set "SIM="
if not exist "%SIMFILE%" exit /b 0
set /p SIM=<"%SIMFILE%"
del "%SIMFILE%" >nul 2>&1
exit /b 0

:check_sim
rem Compares SIM with the expected CRC. %1 = tag.
if "!SIM!"=="!SIM:crc=%EXPECTED_CRC%=!" (
    echo [FAIL] %1: expected crc=%EXPECTED_CRC%, sim output: "%SIM%"
    exit /b 1
)
echo [OK] %1: --check passed, --sim 5 -^> crc=%EXPECTED_CRC%
exit /b 0

rem ------------------------------------------------------------------ local
:run_local
set "TAG=%~3"
set "DIR=%~1"
set "EXE=%~2"
if not exist "%DIR%\%EXE%" (
    echo [skip] %TAG%: %DIR%\%EXE% not found ^(not built^)
    exit /b 0
)
echo [%TAG%] %DIR%\%EXE%
pushd "%DIR%"
".\%EXE%" --check
set "RC=%ERRORLEVEL%"
".\%EXE%" --sim 5 > "%SIMFILE%" 2>nul
popd
if not "%RC%"=="0" (
    echo [FAIL] %TAG%: --check returned an error
    exit /b 1
)
call :read_sim
echo   %SIM%
call :check_sim %TAG%
exit /b %ERRORLEVEL%
exit /b 0

rem ------------------------------------------------------------------ WSL
:run_wsl
set "TAG=%~1"
set "DIR=%~2"
set "EXE=%~3"
call "%~dp0wslenv.bat" >nul 2>&1
if errorlevel 1 (
    echo [skip] %TAG%: WSL with Ubuntu is not available
    exit /b 0
)
wsl -d %WSL_DISTRO% -- bash -lc "cd '%WSL_ROOT%/%DIR%' && [ -x './%EXE%' ]"
if errorlevel 1 (
    echo [skip] %TAG%: %DIR%/%EXE% not found ^(not built^)
    exit /b 0
)
echo [%TAG%] %DIR%/%EXE%  (WSL %WSL_DISTRO%)
wsl -d %WSL_DISTRO% -- bash -lc "cd '%WSL_ROOT%/%DIR%' && './%EXE%' --check"
if errorlevel 1 (
    echo [FAIL] %TAG%: --check returned an error
    exit /b 1
)
wsl -d %WSL_DISTRO% -- bash -lc "cd '%WSL_ROOT%/%DIR%' && './%EXE%' --sim 5" > "%SIMFILE%" 2>nul
call :read_sim
echo   %SIM%
call :check_sim %TAG%
exit /b %ERRORLEVEL%
exit /b 0

rem ------------------------------------------------------------------ Node
:run_wasm
set "TAG=%~1"
set "DIR=build\wasm"
set "JS=boulder_null.js"
if not exist "%DIR%\%JS%" (
    echo [skip] %TAG%: %DIR%\%JS% not found ^(not built^)
    exit /b 0
)
set "NODE="
where node >nul 2>&1
if not errorlevel 1 set "NODE=node"
if not defined NODE if defined EMSDK_NODE if exist "%EMSDK_NODE%" set "NODE=%EMSDK_NODE%"
if not defined NODE for /d %%N in ("%USERPROFILE%\emsdk\node\*" "C:\emsdk\node\*" "D:\emsdk\node\*") do (
    if not defined NODE if exist "%%~fN\node.exe" set "NODE=%%~fN\node.exe"
)
if not defined NODE (
    echo [skip] %TAG%: Node.js not found; boulder.html was built, logic not executed
    exit /b 0
)
echo [%TAG%] %DIR%\%JS%  (via %NODE%)
pushd "%DIR%"
"%NODE%" %JS% --check
set "RC=%ERRORLEVEL%"
"%NODE%" %JS% --sim 5 > "%SIMFILE%" 2>nul
popd
if not "%RC%"=="0" (
    echo [FAIL] %TAG%: --check returned an error
    exit /b 1
)
call :read_sim
echo   %SIM%
call :check_sim %TAG%
exit /b %ERRORLEVEL%
exit /b 0
