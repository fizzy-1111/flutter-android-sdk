# Flutter / Android / JDK — one-shot local SDK bootstrap
# Installs Flutter + JDK 17 + Android SDK under .sdk\ (repo-local only)
# Usage:  .\setup-sdk.ps1

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$SdkRepoRoot = $PSScriptRoot
if (-not $SdkRepoRoot) { $SdkRepoRoot = (Get-Location).Path }

$SdkRoot     = Join-Path $SdkRepoRoot '.sdk'
$DlDir       = Join-Path $SdkRoot 'downloads'
$FlutterHome = Join-Path $SdkRoot 'flutter'
$AndroidHome = Join-Path $SdkRoot 'android'
$JavaHome    = Join-Path $SdkRoot 'jdk'

New-Item -ItemType Directory -Force -Path $SdkRoot, $DlDir, $AndroidHome | Out-Null

function Write-Step($msg) {
    Write-Host ''
    Write-Host "=== $msg ===" -ForegroundColor Cyan
}

function Ensure-Download($url, $outFile) {
    if ((Test-Path $outFile) -and ((Get-Item $outFile).Length -gt 1MB)) {
        Write-Host "Already downloaded: $outFile"
        return
    }
    Write-Host "Downloading: $url"
    curl.exe -L --retry 3 --retry-delay 2 -o $outFile $url
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $url" }
}

# --- JDK 17 ---
Write-Step 'JDK 17 (Temurin)'
$jdkZip = Join-Path $DlDir 'jdk17.zip'
if (-not (Test-Path (Join-Path $JavaHome 'bin\java.exe'))) {
    Ensure-Download 'https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jdk/hotspot/normal/eclipse?project=jdk' $jdkZip
    $tmp = Join-Path $DlDir 'jdk_extract'
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    tar.exe -xf $jdkZip -C $tmp
    $inner = Get-ChildItem $tmp -Directory | Select-Object -First 1
    if (Test-Path $JavaHome) { Remove-Item $JavaHome -Recurse -Force }
    Move-Item $inner.FullName $JavaHome
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
& (Join-Path $JavaHome 'bin\java.exe') -version

# --- Flutter ---
Write-Step 'Flutter SDK (stable)'
if (-not (Test-Path (Join-Path $FlutterHome 'bin\flutter.bat'))) {
    $rel = Invoke-RestMethod -Uri 'https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json'
    $hash = $rel.current_release.stable
    $flutterRel = $rel.releases | Where-Object { $_.hash -eq $hash } | Select-Object -First 1
    $flutterUrl = "https://storage.googleapis.com/flutter_infra_release/releases/$($flutterRel.archive)"
    Write-Host "Version: $($flutterRel.version)"
    $flutterZip = Join-Path $DlDir 'flutter_windows-stable.zip'
    Ensure-Download $flutterUrl $flutterZip
    if (Test-Path $FlutterHome) { Remove-Item $FlutterHome -Recurse -Force }
    tar.exe -xf $flutterZip -C $SdkRoot
}
Write-Host "Flutter: $FlutterHome"

# --- Android cmdline-tools ---
Write-Step 'Android cmdline-tools'
$sdkmanager = Join-Path $AndroidHome 'cmdline-tools\latest\bin\sdkmanager.bat'
if (-not (Test-Path $sdkmanager)) {
    $cmdZip = Join-Path $DlDir 'commandlinetools-win.zip'
    Ensure-Download 'https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip' $cmdZip
    $tmp = Join-Path $DlDir 'cmdtools_extract'
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    tar.exe -xf $cmdZip -C $tmp
    $latestDir = Join-Path $AndroidHome 'cmdline-tools\latest'
    New-Item -ItemType Directory -Force -Path (Split-Path $latestDir) | Out-Null
    if (Test-Path $latestDir) { Remove-Item $latestDir -Recurse -Force }
    Move-Item (Join-Path $tmp 'cmdline-tools') $latestDir
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

$env:JAVA_HOME = $JavaHome
$env:ANDROID_HOME = $AndroidHome
$env:ANDROID_SDK_ROOT = $AndroidHome
$env:Path = "$(Join-Path $JavaHome 'bin');$(Join-Path $AndroidHome 'cmdline-tools\latest\bin');$env:Path"

Write-Step 'Accept Android licenses'
1..120 | ForEach-Object { 'y' } | & $sdkmanager --sdk_root=$AndroidHome --licenses | Out-Null

Write-Step 'Install Android SDK packages'
if (Test-Path (Join-Path $AndroidHome '.temp')) {
    Remove-Item (Join-Path $AndroidHome '.temp') -Recurse -Force -ErrorAction SilentlyContinue
}
& $sdkmanager --sdk_root=$AndroidHome `
    'platform-tools' `
    'platforms;android-36' `
    'platforms;android-35' `
    'platforms;android-34' `
    'build-tools;36.0.0' `
    'build-tools;35.0.0' `
    'build-tools;34.0.0' `
    'build-tools;28.0.3' `
    'emulator'

Write-Step 'Done'
Write-Host ''
Write-Host 'Activate this session with:' -ForegroundColor Green
Write-Host '  . .\activate.ps1'
Write-Host ''
Write-Host 'Then verify:'
Write-Host '  flutter doctor'
Write-Host ''
