# Build a Flutter Android APK and install it on a connected device.
# Works with any Flutter project (root or client/ subfolder).
#
# Usage:
#   .\build-and-install.ps1 -Project C:\path\to\app
#   .\build-and-install.ps1 -Project C:\path\to\app -PackageId com.example.app
#   .\build-and-install.ps1 -Project .\client -SkipBuild -Serial <id>
#
# Env:
#   FLUTTER_PROJECT   default -Project if unset
#   FLUTTER_PACKAGE_ID default -PackageId if unset

param(
    [string]$Project = '',
    [string]$PackageId = '',
    [switch]$Mirror,
    [string]$Serial = '',
    [switch]$SkipBuild,
    [switch]$SkipScrcpy
)

$ErrorActionPreference = 'Stop'

$SdkRepoRoot = $PSScriptRoot
if (-not $SdkRepoRoot) { $SdkRepoRoot = (Get-Location).Path }

if (-not $env:FLUTTER_ROOT) {
    . (Join-Path $SdkRepoRoot 'activate.ps1')
}

if (-not $Project) { $Project = $env:FLUTTER_PROJECT }
if (-not $Project) {
    Write-Error @"
Missing -Project. Pass a Flutter app path, e.g.:
  .\build-and-install.ps1 -Project C:\tools\RemoteTV\client -PackageId com.remotetv.remotetv
Or set FLUTTER_PROJECT / FLUTTER_PACKAGE_ID.
"@
}

$ProjectRoot = (Resolve-Path $Project).Path
$ClientRoot = $ProjectRoot
if (-not (Test-Path (Join-Path $ClientRoot 'pubspec.yaml'))) {
    $nested = Join-Path $ProjectRoot 'client'
    if (Test-Path (Join-Path $nested 'pubspec.yaml')) {
        $ClientRoot = $nested
    } else {
        Write-Error "Flutter project not found at $ProjectRoot (no pubspec.yaml)."
    }
}

if (-not $PackageId) { $PackageId = $env:FLUTTER_PACKAGE_ID }
if (-not $PackageId) {
    # Best-effort: read applicationId from android/app/build.gradle*
    $gradleCandidates = @(
        (Join-Path $ClientRoot 'android\app\build.gradle.kts'),
        (Join-Path $ClientRoot 'android\app\build.gradle')
    )
    foreach ($g in $gradleCandidates) {
        if (-not (Test-Path $g)) { continue }
        $text = Get-Content $g -Raw
        if ($text -match 'applicationId\s*=\s*"([^"]+)"' -or $text -match 'applicationId\s+"([^"]+)"') {
            $PackageId = $Matches[1]
            break
        }
    }
}
if (-not $PackageId) {
    Write-Error 'Missing -PackageId (could not auto-detect applicationId). Pass -PackageId com.example.app'
}

$ScrcpyDir = if ($env:SCRCPY_HOME) { $env:SCRCPY_HOME } else { 'C:\tools\scrcpy-win64-v4.0\scrcpy-win64-v4.0' }
$AdbExe = if ($env:ANDROID_HOME) {
    Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
} else {
    Join-Path $ScrcpyDir 'adb.exe'
}

$ApkPath = Join-Path $ClientRoot 'build\app\outputs\flutter-apk\app-debug.apk'

Write-Host ''
Write-Host '  Flutter build + install' -ForegroundColor Cyan
Write-Host "  Project : $ClientRoot"
Write-Host "  Package : $PackageId"
Write-Host ''

function Get-AdbDevices {
    & $AdbExe devices | Select-Object -Skip 1 |
        Where-Object { $_ -match '\S' } |
        ForEach-Object {
            $parts = ($_ -split '\s+', 2)
            [pscustomobject]@{ Serial = $parts[0]; State = $parts[1] }
        }
}

$devices = @(Get-AdbDevices | Where-Object { $_.State -eq 'device' })
if ($devices.Count -eq 0) {
    Write-Error 'No Android device connected. Plug USB or enable wireless debugging.'
}
if (-not $Serial) {
    if ($devices.Count -gt 1) {
        $devices | ForEach-Object { Write-Host "  - $($_.Serial)" }
        Write-Error 'Multiple devices — pass -Serial <id>.'
    }
    $Serial = $devices[0].Serial
}
Write-Host "  Device : $Serial"

if (-not $SkipBuild) {
    Write-Host ''
    Write-Host '=== flutter build apk --debug ===' -ForegroundColor Cyan
    Push-Location $ClientRoot
    try {
        flutter pub get
        flutter build apk --debug
        if ($LASTEXITCODE -ne 0) { throw "flutter build failed ($LASTEXITCODE)" }
    } finally {
        Pop-Location
    }
}

if (-not (Test-Path $ApkPath)) {
    Write-Error "APK not found: $ApkPath"
}
Write-Host "  APK    : $ApkPath"

if (-not $SkipScrcpy) {
    Write-Host ''
    Write-Host '=== starting scrcpy ===' -ForegroundColor Cyan
    $connect = Join-Path $SdkRepoRoot 'connect-phone.ps1'
    $connectArgs = @{ Serial = $Serial; NoWait = $true }
    if ($Mirror) { $connectArgs.Mirror = $true }
    & $connect @connectArgs
    Start-Sleep -Seconds 3
}

Write-Host ''
Write-Host '=== adb install ===' -ForegroundColor Cyan
& $AdbExe -s $Serial install -r $ApkPath
if ($LASTEXITCODE -ne 0) { throw "adb install failed ($LASTEXITCODE)" }

Write-Host ''
Write-Host '=== launch app ===' -ForegroundColor Cyan
& $AdbExe -s $Serial shell monkey -p $PackageId -c android.intent.category.LAUNCHER 1

Write-Host ''
Write-Host '  Done. App installed and launched.' -ForegroundColor Green
Write-Host "  Package: $PackageId"
Write-Host ''
