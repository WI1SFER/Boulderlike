#requires -Version 5.1
<#
  Boulderlike one-click setup (Windows).

  Checks every required component and installs only the missing ones:
    Git, Python 3, C compiler (WinLibs), CMake, Ninja,
    Emscripten SDK, WSL Ubuntu with build-essential/cmake/ninja-build.
  Components that are already present are skipped.
  Finally builds all three platforms from source via build-all.bat.

  Run from the repository root:
    setup.bat
    setup.bat -NoPause
#>
[CmdletBinding()]
param(
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'
$script:RepoRoot = Split-Path -Parent $PSScriptRoot
$script:LogPath  = Join-Path $env:TEMP 'boulderlike-setup.log'

# ------------------------------------------------------------------ output
function Write-Head([string]$Text) { Write-Host ''; Write-Host "=== $Text ===" -ForegroundColor Cyan }
function Write-Info([string]$Text) { Write-Host "[i] $Text" }
function Write-Ok([string]$Text)   { Write-Host "[OK] $Text" -ForegroundColor Green }
function Write-Skip([string]$Text) { Write-Host "[skip] $Text" -ForegroundColor DarkGray }
function Write-Warn2([string]$Text){ Write-Host "[!!] $Text" -ForegroundColor Yellow }
function Write-Err([string]$Text)  { Write-Host "[FAIL] $Text" -ForegroundColor Red }

# ------------------------------------------------------------------ PATH
function Update-SessionPath {
    $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $u = [Environment]::GetEnvironmentVariable('Path', 'User')
    $parts = @()
    if ($m) { $parts += $m }
    if ($u) { $parts += $u }
    $env:Path = $parts -join ';'
}

function Add-PathFront([string]$Dir) {
    if (-not $Dir) { return }
    if (-not (Test-Path -LiteralPath $Dir)) { return }
    try { $full = (Resolve-Path -LiteralPath $Dir).Path } catch { return }
    $cur = ';' + $env:Path + ';'
    if ($cur -notlike "*;$full;*") { $env:Path = "$full;$env:Path" }
}

function Find-WinLibsBin {
    $bases = @()
    if ($env:WINGET_PACKAGES) { $bases += $env:WINGET_PACKAGES }
    $bases += (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages')
    if ($env:ProgramFiles) { $bases += (Join-Path $env:ProgramFiles 'WinGet\Packages') }
    foreach ($base in $bases) {
        if (-not $base) { continue }
        if (-not (Test-Path -LiteralPath $base)) { continue }
        $dirs = Get-ChildItem -LiteralPath $base -Directory -Filter 'BrechtSanders.WinLibs.POSIX.UCRT_*' -ErrorAction SilentlyContinue
        foreach ($d in @($dirs)) {
            $bin = Join-Path $d.FullName 'mingw64\bin'
            if (Test-Path -LiteralPath (Join-Path $bin 'gcc.exe')) { return $bin }
        }
    }
    return $null
}

function Add-KnownPaths {
    Add-PathFront (Join-Path $env:ProgramFiles 'Git\cmd')
    Add-PathFront (Join-Path $env:ProgramFiles 'Git\bin')
    $wl = Find-WinLibsBin
    if ($wl) { Add-PathFront $wl }
    $pydirs = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python313'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python313\Scripts'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312\Scripts'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Python\Launcher')
    )
    foreach ($d in $pydirs) {
        if (Test-Path -LiteralPath $d) { Add-PathFront $d }
    }
}

function Refresh-Path {
    Update-SessionPath
    Add-KnownPaths
}

# ------------------------------------------------------------------ detect
function Test-Cmd([string]$Name) {
    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Test-Python3 {
    $ErrorActionPreference = 'SilentlyContinue'
    $global:LASTEXITCODE = 1
    try {
        & python -c "import sys; sys.exit(0 if sys.version_info[0] == 3 else 1)" 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    } catch { }
    $global:LASTEXITCODE = 1
    try {
        & py -3 -c "import sys; sys.exit(0 if sys.version_info[0] == 3 else 1)" 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    } catch { }
    return $false
}

function Get-RealPythonExe {
    $ErrorActionPreference = 'SilentlyContinue'
    $exe = $null
    $global:LASTEXITCODE = 1
    try {
        $exe = (& python -c "import sys; print(sys.executable)" 2>$null | Select-Object -First 1)
        if ($LASTEXITCODE -ne 0) { $exe = $null }
    } catch { $exe = $null }
    if (-not $exe) {
        $global:LASTEXITCODE = 1
        try {
            $exe = (& py -3 -c "import sys; print(sys.executable)" 2>$null | Select-Object -First 1)
            if ($LASTEXITCODE -ne 0) { $exe = $null }
        } catch { $exe = $null }
    }
    if ($exe) { return $exe.ToString().Trim() }
    return $null
}

function Get-PythonVersion {
    $ErrorActionPreference = 'SilentlyContinue'
    $v = $null
    $global:LASTEXITCODE = 1
    try { $v = (& python --version 2>&1 | Select-Object -First 1) } catch { }
    if ($v -and ($v.ToString() -match 'Python 3')) { return $v.ToString().Trim() }
    $v = $null
    $global:LASTEXITCODE = 1
    try { $v = (& py -3 --version 2>&1 | Select-Object -First 1) } catch { }
    if ($v) { return ($v.ToString().Trim() + ' (py -3)') }
    return 'unknown'
}

function Test-Admin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

# ------------------------------------------------------------------ WSL
function Get-UbuntuDistro {
    if (-not (Test-Cmd 'wsl.exe')) { return $null }
    $ErrorActionPreference = 'SilentlyContinue'
    $lines = @()
    try { $lines = @(& wsl.exe -l -q 2>$null) } catch { return $null }
    foreach ($l in @($lines)) {
        $s = [string]$l
        $s = $s -replace "`0", ''
        $s = $s -replace "`r", ''
        $s = $s -replace "`n", ''
        $s = $s -replace ([string][char]0xFEFF), ''
        $s = $s.Trim()
        if ($s -like 'Ubuntu*') { return $s }
    }
    return $null
}

function Test-WslDistro([string]$Name) {
    if (-not $Name) { return $false }
    $ErrorActionPreference = 'SilentlyContinue'
    $global:LASTEXITCODE = 1
    try {
        & wsl.exe -d $Name -- true 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
}

# ------------------------------------------------------------------ emsdk
function Find-EmsdkDir {
    $cands = @()
    if ($env:EMSDK) { $cands += $env:EMSDK }
    $cands += @(
        (Join-Path $HOME 'emsdk'),
        (Join-Path $HOME 'emsdk\emsdk'),
        'C:\emsdk',
        'C:\emsdk\emsdk',
        'D:\emsdk',
        (Join-Path (Split-Path -Parent $script:RepoRoot) 'emsdk')
    )
    foreach ($c in $cands) {
        if (-not $c) { continue }
        if (Test-Path -LiteralPath (Join-Path $c 'emsdk.bat')) { return $c }
        if (Test-Path -LiteralPath (Join-Path $c 'emsdk_env.bat')) { return $c }
    }
    return $null
}

function Test-Emcc([string]$Dir) {
    $ErrorActionPreference = 'SilentlyContinue'
    $global:LASTEXITCODE = 1
    try {
        & cmd.exe /c "call `"$Dir\emsdk_env.bat`" >nul 2>&1 && emcc --version >nul 2>&1"
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
}

function Install-EmsdkUpdate([string]$Dir) {
    Write-Info "Preparing emsdk in $Dir (downloads about 1 GB on the first run; please wait)..."
    & cmd.exe /c "cd /d `"$Dir`" && emsdk.bat install latest && emsdk.bat activate latest" | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "emsdk install/activate failed (exit code $LASTEXITCODE)." }
    if (-not (Test-Emcc $Dir)) { throw "emsdk is installed in $Dir but emcc is not usable." }
}

# ------------------------------------------------------------------ winget
function Install-WingetPackage([string]$Id) {
    if (-not (Test-Cmd 'winget.exe')) {
        throw "winget is not available. Install 'App Installer' from Microsoft Store and run setup.bat again."
    }
    Write-Info "winget install $Id ..."
    & winget.exe install --id $Id -e --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Host
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        Write-Warn2 "winget returned exit code $code for $Id; checking whether the component appeared anyway."
    }
    Refresh-Path
}

# ------------------------------------------------------------------ main
function Invoke-Main {
    Set-Location -LiteralPath $script:RepoRoot
    Write-Head 'Boulderlike setup'
    Write-Info "Repository: $script:RepoRoot"
    Write-Info "Log file:   $script:LogPath"
    if (Test-Admin) { Write-Info 'Running as administrator.' } else { Write-Info 'Running as a regular user.' }

    # 1. Git
    Write-Head '1/7 Git'
    if (Test-Cmd 'git') {
        $gv = (& git --version 2>&1 | Select-Object -First 1)
        Write-Skip "Git is already installed: $gv"
    } else {
        Install-WingetPackage 'Git.Git'
        if (-not (Test-Cmd 'git')) { throw 'Git installation failed.' }
        Write-Ok "Git installed: $(& git --version 2>&1 | Select-Object -First 1)"
    }

    # 2. Python
    Write-Head '2/7 Python 3'
    if (Test-Python3) {
        Write-Skip "Python 3 is already installed: $(Get-PythonVersion)"
    } else {
        Install-WingetPackage 'Python.Python.3.13'
        if (-not (Test-Python3)) { throw 'Python 3 installation failed. Install Python 3.13 manually and run setup.bat again.' }
        Write-Ok "Python 3 installed: $(Get-PythonVersion)"
    }
    $pyExe = Get-RealPythonExe
    if ($pyExe -and (Test-Path -LiteralPath $pyExe)) {
        Add-PathFront (Split-Path -Parent $pyExe)
        Write-Info "Python interpreter: $pyExe"
    }

    # 3. Compiler / CMake / Ninja
    Write-Head '3/7 C compiler, CMake, Ninja (WinLibs)'
    if (Test-Cmd 'gcc') {
        Write-Skip "gcc is already installed: $(& gcc --version 2>&1 | Select-Object -First 1)"
    } else {
        Install-WingetPackage 'BrechtSanders.WinLibs.POSIX.UCRT'
        if (-not (Test-Cmd 'gcc')) { throw 'gcc installation failed (WinLibs).' }
        Write-Ok "gcc installed: $(& gcc --version 2>&1 | Select-Object -First 1)"
    }
    if (Test-Cmd 'cmake') {
        Write-Skip "cmake is already installed: $(& cmake --version 2>&1 | Select-Object -First 1)"
    } else {
        Install-WingetPackage 'Kitware.CMake'
        if (-not (Test-Cmd 'cmake')) { throw 'cmake installation failed.' }
        Write-Ok "cmake installed: $(& cmake --version 2>&1 | Select-Object -First 1)"
    }
    if (Test-Cmd 'ninja') {
        Write-Skip "ninja is already installed: $(& ninja --version 2>&1 | Select-Object -First 1)"
    } else {
        Install-WingetPackage 'Ninja-build.Ninja'
        if (-not (Test-Cmd 'ninja')) { throw 'ninja installation failed.' }
        Write-Ok "ninja installed: $(& ninja --version 2>&1 | Select-Object -First 1)"
    }

    # 4. Emscripten SDK
    Write-Head '4/7 Emscripten SDK (Web)'
    if (Test-Cmd 'emcc') {
        Write-Skip "emcc is already in PATH: $((Get-Command emcc).Source)"
    } else {
        $emsdkDir = Find-EmsdkDir
        if ($emsdkDir) {
            if (Test-Emcc $emsdkDir) {
                Write-Skip "emsdk is already installed and usable: $emsdkDir"
            } else {
                Write-Info "emsdk found at $emsdkDir; finishing installation/activation..."
                Install-EmsdkUpdate $emsdkDir
                Write-Ok "emsdk ready: $emsdkDir"
            }
        } else {
            $target = Join-Path $HOME 'emsdk'
            if (Test-Path -LiteralPath $target) {
                Write-Warn2 "Removing incomplete emsdk folder: $target"
                Remove-Item -LiteralPath $target -Recurse -Force
            }
            Write-Info "Cloning emsdk into $target ..."
            & git clone https://github.com/emscripten-core/emsdk.git $target | Out-Host
            if ($LASTEXITCODE -ne 0) { throw 'git clone of emsdk failed.' }
            Install-EmsdkUpdate $target
            Write-Ok "emsdk installed: $target"
        }
    }

    # 5. WSL Ubuntu
    Write-Head '5/7 WSL Ubuntu (Linux)'
    $distro = Get-UbuntuDistro
    if ($distro) {
        if (-not (Test-WslDistro $distro)) {
            Write-Warn2 "WSL distribution '$distro' is registered but does not start."
            Write-Info "Open 'Ubuntu' from the Start menu once (finish the first-run setup), then run setup.bat again."
            return 2
        }
        Write-Skip "WSL distribution is already installed: $distro"
    } else {
        Write-Info 'Installing WSL Ubuntu (this may take a few minutes; no first-run prompt)...'
        if (Test-Admin) {
            & wsl.exe --install -d Ubuntu --no-launch | Out-Host
            $code = $LASTEXITCODE
            if ($code -ne 0) { Write-Warn2 "wsl --install returned exit code $code." }
        } else {
            # Elevate only the WSL installation. WinLibs, emsdk and the build
            # itself must run as the regular user: an elevated Emscripten link
            # creates boulder_null.js with an Administrators-only ACL.
            $helper = Join-Path $env:TEMP 'boulderlike-wsl-install.ps1'
            $hlog   = Join-Path $env:TEMP 'boulderlike-wsl-install.log'
            $helperText = @'
param([string]$LogPath)
& wsl.exe --install -d Ubuntu --no-launch *> $LogPath
"EXIT=$LASTEXITCODE" | Add-Content -Path $LogPath
'@
            Set-Content -LiteralPath $helper -Value $helperText -Encoding ASCII
            if (Test-Path -LiteralPath $hlog) { Remove-Item -LiteralPath $hlog -Force }
            Write-Info 'Administrator rights are required to install WSL Ubuntu. Confirm the UAC prompt...'
            $argLine = '-NoProfile -ExecutionPolicy Bypass -File "' + $helper + '" -LogPath "' + $hlog + '"'
            try {
                Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argLine -Wait
            } catch {
                throw 'Elevation was cancelled or failed. WSL Ubuntu is required for the Linux build. Run setup.bat again and accept the UAC prompt.'
            }
            if (Test-Path -LiteralPath $hlog) {
                Get-Content -LiteralPath $hlog -ErrorAction SilentlyContinue | Select-Object -Last 5 | ForEach-Object { Write-Info ([string]$_) }
            } else {
                Write-Warn2 'The elevated WSL installer did not leave a log file.'
            }
        }
        $distro = $null
        for ($i = 0; $i -lt 60; $i++) {
            $distro = Get-UbuntuDistro
            if ($distro -and (Test-WslDistro $distro)) { break }
            Start-Sleep -Seconds 2
        }
        if (-not $distro -or -not (Test-WslDistro $distro)) {
            Write-Warn2 'Ubuntu is not ready yet. Windows may require a reboot after enabling WSL.'
            Write-Info 'Reboot the PC and run setup.bat again: completed steps will be skipped.'
            return 2
        }
        Write-Ok "WSL Ubuntu installed: $distro"
    }

    $wslToolsOk = $false
    $global:LASTEXITCODE = 1
    & wsl.exe -d $distro -u root -- bash -lc 'command -v gcc >/dev/null 2>&1 && command -v cmake >/dev/null 2>&1 && command -v ninja >/dev/null 2>&1' | Out-Null
    if ($LASTEXITCODE -eq 0) { $wslToolsOk = $true }
    if ($wslToolsOk) {
        Write-Skip "WSL build tools are already installed in $distro (gcc, cmake, ninja)."
    } else {
        Write-Info "Installing build-essential, cmake, ninja-build in $distro ..."
        & wsl.exe -d $distro -u root -- bash -lc 'apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq build-essential cmake ninja-build' | Out-Host
        if ($LASTEXITCODE -ne 0) {
            throw "apt-get install failed inside WSL ($distro). Check the Internet connection in Ubuntu."
        }
        $global:LASTEXITCODE = 1
        & wsl.exe -d $distro -u root -- bash -lc 'command -v gcc >/dev/null 2>&1 && command -v cmake >/dev/null 2>&1 && command -v ninja >/dev/null 2>&1' | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "WSL build tools are still missing in $distro after apt-get." }
        Write-Ok "WSL build tools installed in $distro."
    }

    # 6. Build everything from source
    Write-Head '6/7 Building all platforms from source'
    & cmd.exe /c 'build-all.bat' | Out-Host
    $buildCode = $LASTEXITCODE
    if ($buildCode -ne 0) { throw "build-all.bat failed (exit code $buildCode). See the messages above." }
    if (Test-Admin) {
        # Make artifacts created by an elevated build readable/writable for the
        # regular user (boulder_null.js gets an Administrators-only ACL otherwise).
        Write-Info 'Running elevated: granting the current user full control on build\ ...'
        & icacls.exe (Join-Path $script:RepoRoot 'build') /grant "$($env:USERNAME):(OI)(CI)F" /T /C /Q | Out-Null
    }
    Write-Ok 'All platforms built and verified.'

    # 7. Done
    Write-Head '7/7 Done'
    Write-Host '  Windows: build\win32\boulder.exe'
    Write-Host '  Web:     build\wasm\boulder.html'
    Write-Host '  Linux:   run-linux.bat'
    return 0
}

# ------------------------------------------------------------------ entry
Refresh-Path

$code = 1
try { Start-Transcript -Path $script:LogPath -Force | Out-Null } catch { }
try {
    $code = Invoke-Main
} catch {
    Write-Err $_.Exception.Message
    $code = 1
} finally {
    try { Stop-Transcript | Out-Null } catch { }
}

if (-not $NoPause) {
    Write-Host ''
    Read-Host 'Press Enter to close' | Out-Null
}
exit $code
