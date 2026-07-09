# flutter-android-sdk

Portable local toolchain for Flutter + Android + JDK on Windows. Shared by any Flutter project (RemoteTV, future apps, etc.).

```
flutter-android-sdk/
  setup-sdk.ps1          # download/install Flutter, JDK 17, Android SDK
  activate.ps1           # session PATH + env (dot-source)
  build-and-install.ps1  # build APK + adb install (+ optional scrcpy)
  connect-phone.ps1      # scrcpy virtual display / mirror
  .sdk/                  # local binaries (gitignored — run setup-sdk.ps1)
```

`.sdk/` is **not** committed (multi-GB). Clone this repo, then bootstrap once.

## Setup

```powershell
cd C:\tools\flutter-android-sdk
.\setup-sdk.ps1          # first time only
. .\activate.ps1         # every new PowerShell session
flutter doctor
```

Optional: set `FLUTTER_ANDROID_SDK=C:\tools\flutter-android-sdk` so other projects can find this repo.

Optional scrcpy: install under `C:\tools\scrcpy-win64-v4.0\scrcpy-win64-v4.0`, or set `SCRCPY_HOME`.

## Activate

```powershell
. C:\tools\flutter-android-sdk\activate.ps1
# flutter, dart, java, adb, sdkmanager on PATH
deactivate               # restore previous PATH
```

## Build & install any Flutter app

```powershell
. .\activate.ps1
.\build-and-install.ps1 -Project C:\path\to\flutter\app -PackageId com.example.app
```

- `-Project` may be the app root (has `pubspec.yaml`) or a parent that contains `client\`.
- If `-PackageId` is omitted, the script tries to read `applicationId` from `android/app/build.gradle(.kts)`.
- Or set env: `FLUTTER_PROJECT`, `FLUTTER_PACKAGE_ID`.

Useful switches: `-SkipBuild`, `-SkipScrcpy`, `-Mirror`, `-Serial <id>`.

## Connect phone (scrcpy)

```powershell
.\connect-phone.ps1              # virtual display 1920x1080
.\connect-phone.ps1 -Mirror      # mirror physical screen
.\connect-phone.ps1 -Serial <id>
```

## Use from another project

In that project's `activate.ps1` / build scripts, resolve this SDK and dot-source it:

```powershell
$Sdk = if ($env:FLUTTER_ANDROID_SDK) { $env:FLUTTER_ANDROID_SDK } else { 'C:\tools\flutter-android-sdk' }
. (Join-Path $Sdk 'activate.ps1')
```

Then call `build-and-install.ps1` / `connect-phone.ps1` from the SDK path (or thin wrappers in the app repo).
