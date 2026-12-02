# Build a release APK on Windows.
#
# Why this script:
# AGP / Kotlin are unreliable with non-ASCII project paths, so the script copies
# the source into an ASCII-only workspace, builds there, and copies the APK back.
#
# Usage (from the project root):
#   powershell -ExecutionPolicy Bypass -File tools\build_apk.ps1

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$work = "D:\dev\english_paradise_build"
$releaseDir = Join-Path $root "release"
$apkName = "english-paradise-v1.1.7.apk"

$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter) {
    $fallback = "D:\dev\flutter\bin\flutter.bat"
    if (Test-Path $fallback) { $flutter = $fallback }
}
if (-not $flutter) {
    throw "Flutter not found. Install Flutter 3.50+ and add it to PATH."
}

Write-Host "==> Preparing ASCII workspace: $work"
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
New-Item -ItemType Directory -Path $work | Out-Null

$copyItems = @(
    "lib", "assets", "android", "ios",
    ".metadata", "pubspec.yaml", "pubspec.lock", "analysis_options.yaml"
)
foreach ($item in $copyItems) {
    $source = Join-Path $root $item
    if (Test-Path $source) {
        Copy-Item -Path $source -Destination $work -Recurse -Force
    }
}

Push-Location $work
try {
    Write-Host "==> flutter pub get"
    & $flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed" }

    Write-Host "==> flutter build apk --release"
    & $flutter build apk --release
    if ($LASTEXITCODE -ne 0) { throw "APK build failed" }

    $apk = Join-Path $work "build\app\outputs\flutter-apk\app-release.apk"
    if (-not (Test-Path $apk)) { throw "APK not found: $apk" }

    New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
    $dest = Join-Path $releaseDir $apkName
    Copy-Item $apk $dest -Force
    $size = [math]::Round((Get-Item $dest).Length / 1MB, 1)
    Write-Host ""
    Write-Host "==> Build succeeded"
    Write-Host "    $dest ($size MB)"
    Write-Host "    Signed with the debug key. Configure a keystore before distribution."
}
finally {
    Pop-Location
}
