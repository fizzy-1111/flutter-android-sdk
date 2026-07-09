# Connect phone via scrcpy (virtual display = emulator-like, or mirror)
# Usage:
#   .\connect-phone.ps1              # virtual display 1920x1080
#   .\connect-phone.ps1 -Mirror      # mirror physical screen
#   .\connect-phone.ps1 -Serial <id> # pick a specific device

param(
    [switch]$Mirror,
    [string]$Serial = '',
    [int]$Width = 1920,
    [int]$Height = 1080,
    [int]$Dpi = 520,
    [switch]$NoWait
)

$ErrorActionPreference = 'Stop'

$ScrcpyDir = if ($env:SCRCPY_HOME -and (Test-Path $env:SCRCPY_HOME)) {
    $env:SCRCPY_HOME
} else {
    'C:\tools\scrcpy-win64-v4.0\scrcpy-win64-v4.0'
}
$ScrcpyExe = Join-Path $ScrcpyDir 'scrcpy.exe'
$AdbExe    = Join-Path $ScrcpyDir 'adb.exe'
$FossifyPkg = 'org.fossify.home'
$FossifyApk = Join-Path $ScrcpyDir 'fossify-home.apk'

if (-not (Test-Path $ScrcpyExe)) {
    Write-Error "scrcpy not found: $ScrcpyExe`nSet SCRCPY_HOME or install scrcpy under C:\tools\scrcpy-win64-v4.0\..."
}

# Prefer SDK Android platform-tools adb if env is active, else scrcpy's adb
if ($env:ANDROID_HOME -and (Test-Path (Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'))) {
    $AdbExe = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
}

function Get-AdbDevices {
    & $AdbExe devices | Select-Object -Skip 1 |
        Where-Object { $_ -match '\S' } |
        ForEach-Object {
            $parts = ($_ -split '\s+', 2)
            [pscustomobject]@{ Serial = $parts[0]; State = $parts[1] }
        }
}

Write-Host ''
Write-Host '  Phone connect (scrcpy)' -ForegroundColor Cyan
Write-Host "  scrcpy : $ScrcpyDir"
Write-Host "  adb    : $AdbExe"
Write-Host ''

$devices = @(Get-AdbDevices | Where-Object { $_.State -eq 'device' })
if ($devices.Count -eq 0) {
    Write-Host 'No device in "device" state. Waiting 15s...' -ForegroundColor Yellow
    & $AdbExe wait-for-device
    Start-Sleep -Seconds 2
    $devices = @(Get-AdbDevices | Where-Object { $_.State -eq 'device' })
}

if ($devices.Count -eq 0) {
    Write-Error "No authorized Android device. Enable USB debugging / wireless debugging and accept the prompt."
}

if (-not $Serial) {
    if ($devices.Count -eq 1) {
        $Serial = $devices[0].Serial
    } else {
        Write-Host 'Multiple devices:'
        $devices | ForEach-Object { Write-Host "  - $($_.Serial) ($($_.State))" }
        Write-Error 'Pass -Serial <id> to choose one.'
    }
}

Write-Host "  Device : $Serial" -ForegroundColor Green

# Ensure Fossify launcher for virtual-display mode (cleaner than OEM launcher)
if (-not $Mirror) {
    $hasFossify = & $AdbExe -s $Serial shell pm path $FossifyPkg 2>$null
    if (-not $hasFossify) {
        if (Test-Path $FossifyApk) {
            Write-Host '  Installing Fossify Launcher for virtual display...'
            & $AdbExe -s $Serial install -r $FossifyApk | Out-Host
        } else {
            Write-Host '  Fossify APK missing — virtual display will use default launcher.' -ForegroundColor Yellow
        }
    }
}

# Stop previous scrcpy windows for a clean start
Get-Process -Name scrcpy -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 400

$scrcpyArgs = @(
    '-s', $Serial,
    '-w',
    '--disable-screensaver',
    '--shortcut-mod=lalt',
    '--mouse-bind=bhbb',
    '--keep-active'
)

if ($Mirror) {
    Write-Host '  Mode   : mirror physical screen'
    $scrcpyArgs += @('-S')  # turn phone screen off while mirroring
} else {
    Write-Host "  Mode   : virtual display ${Width}x${Height}/$Dpi (emulator-like)"
    $scrcpyArgs += @(
        "--new-display=${Width}x${Height}/$Dpi",
        '-x',
        '--no-vd-system-decorations'
    )
    $hasFossify = & $AdbExe -s $Serial shell pm path $FossifyPkg 2>$null
    if ($hasFossify) {
        $scrcpyArgs += "--start-app=$FossifyPkg"
    }

    # Escape -> HOME while scrcpy focused (reuse helper if present)
    $hotkeys = Join-Path $ScrcpyDir 'scrcpy-vd-hotkeys.ps1'
    if (Test-Path $hotkeys) {
        Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $hotkeys
        ) | Out-Null
    }
}

Write-Host ''
Write-Host '  Starting scrcpy...' -ForegroundColor Green
Write-Host ("  " + ($scrcpyArgs -join ' '))
Write-Host ''

Push-Location $ScrcpyDir
try {
    if ($NoWait) {
        Start-Process -FilePath $ScrcpyExe -ArgumentList $scrcpyArgs -WorkingDirectory $ScrcpyDir
        Write-Host '  scrcpy launched in background.'
    } else {
        & $ScrcpyExe @scrcpyArgs
    }
} finally {
    Pop-Location
}
