# Local Flutter / Android / JDK environment
# Usage:  . .\activate.ps1
# Scope:  current PowerShell session only (does not change system PATH)

$ErrorActionPreference = 'Stop'

$SdkRepoRoot = $PSScriptRoot
if (-not $SdkRepoRoot) {
    $SdkRepoRoot = (Get-Location).Path
}

$SdkRoot     = Join-Path $SdkRepoRoot '.sdk'
$FlutterHome = Join-Path $SdkRoot 'flutter'
$AndroidHome = Join-Path $SdkRoot 'android'
$JavaHome    = Join-Path $SdkRoot 'jdk'

foreach ($path in @($SdkRoot, $FlutterHome, $AndroidHome, $JavaHome)) {
    if (-not (Test-Path $path)) {
        Write-Error "Missing: $path`nRun .\setup-sdk.ps1 first."
    }
}

# Keep a one-time backup of the original PATH so deactivate can restore it
if (-not $env:FLUTTER_SDK_ORIGINAL_PATH) {
    $env:FLUTTER_SDK_ORIGINAL_PATH = $env:Path
}

$env:FLUTTER_ANDROID_SDK = $SdkRepoRoot
$env:FLUTTER_ROOT        = $FlutterHome
$env:JAVA_HOME           = $JavaHome
$env:ANDROID_HOME        = $AndroidHome
$env:ANDROID_SDK_ROOT    = $AndroidHome
# Keep Gradle/Android caches inside the SDK repo
$env:GRADLE_USER_HOME    = Join-Path $SdkRoot 'gradle'
$env:PUB_CACHE           = Join-Path $SdkRoot 'pub-cache'
$env:ANDROID_USER_HOME   = Join-Path $SdkRoot 'android-user'
$env:ANDROID_EMULATOR_HOME = Join-Path $SdkRoot 'emulator'
$env:ANDROID_AVD_HOME    = Join-Path $SdkRoot 'avd'

$ScrcpyHome = if ($env:SCRCPY_HOME -and (Test-Path $env:SCRCPY_HOME)) {
    $env:SCRCPY_HOME
} elseif (Test-Path 'C:\tools\scrcpy-win64-v4.0\scrcpy-win64-v4.0') {
    'C:\tools\scrcpy-win64-v4.0\scrcpy-win64-v4.0'
} else {
    $null
}
if ($ScrcpyHome) {
    $env:SCRCPY_HOME = $ScrcpyHome
}

$localBins = @(
    (Join-Path $FlutterHome 'bin'),
    (Join-Path $JavaHome 'bin'),
    (Join-Path $AndroidHome 'cmdline-tools\latest\bin'),
    (Join-Path $AndroidHome 'platform-tools'),
    (Join-Path $AndroidHome 'emulator')
)
if ($ScrcpyHome) { $localBins += $ScrcpyHome }
$localBins = $localBins -join ';'

$env:Path = "$localBins;$env:FLUTTER_SDK_ORIGINAL_PATH"

function global:deactivate {
    if ($env:FLUTTER_SDK_ORIGINAL_PATH) {
        $env:Path = $env:FLUTTER_SDK_ORIGINAL_PATH
    }
    Remove-Item Env:FLUTTER_SDK_ORIGINAL_PATH -ErrorAction SilentlyContinue
    Remove-Item Env:FLUTTER_ANDROID_SDK -ErrorAction SilentlyContinue
    Remove-Item Env:FLUTTER_ROOT -ErrorAction SilentlyContinue
    Remove-Item Env:JAVA_HOME -ErrorAction SilentlyContinue
    Remove-Item Env:ANDROID_HOME -ErrorAction SilentlyContinue
    Remove-Item Env:ANDROID_SDK_ROOT -ErrorAction SilentlyContinue
    Remove-Item Env:GRADLE_USER_HOME -ErrorAction SilentlyContinue
    Remove-Item Env:PUB_CACHE -ErrorAction SilentlyContinue
    Remove-Item Env:ANDROID_USER_HOME -ErrorAction SilentlyContinue
    Remove-Item Env:ANDROID_EMULATOR_HOME -ErrorAction SilentlyContinue
    Remove-Item Env:ANDROID_AVD_HOME -ErrorAction SilentlyContinue
    Remove-Item Env:SCRCPY_HOME -ErrorAction SilentlyContinue
    Remove-Item Function:deactivate -ErrorAction SilentlyContinue
    Write-Host 'Flutter Android SDK env deactivated.'
}

Write-Host ''
Write-Host '  Flutter Android SDK activated' -ForegroundColor Green
Write-Host "  SDK repo : $SdkRepoRoot"
Write-Host "  Flutter  : $FlutterHome"
Write-Host "  Android  : $AndroidHome"
Write-Host "  JDK      : $JavaHome"
if ($ScrcpyHome) {
    Write-Host "  scrcpy   : $ScrcpyHome"
}
Write-Host ''
Write-Host '  Commands: flutter, dart, java, adb, sdkmanager'
Write-Host '  Build   : .\build-and-install.ps1 -Project <path> [-PackageId <id>]'
Write-Host '  Phone   : .\connect-phone.ps1'
Write-Host '  Exit env: deactivate'
Write-Host ''
