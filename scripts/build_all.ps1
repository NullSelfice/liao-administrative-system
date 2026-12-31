# Builds Flutter Windows + Android releases from an ASCII-only staging path,
# copies them into releases/, and builds the single-file Windows launcher.
param(
    [string]$Flutter = "flutter",
    [string]$Version = "1.0.1",
    [string]$ApiBase = "https://www.selfice.pw/las-api"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root "app"
$staging = Join-Path $env:TEMP "liao-admin-build\app"
Write-Output "Staging Flutter project at $staging (ASCII path required by MSBuild)"
robocopy $src $staging /MIR /XD build .dart_tool .git /NFL /NDL /NJH /NJS /NP | Out-Null

Push-Location $staging
try {
    & $Flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed" }
    & $Flutter build windows --release "--dart-define=API_BASE_URL=$ApiBase"
    if ($LASTEXITCODE -ne 0) { throw "flutter build windows failed" }
    & $Flutter build apk --release "--dart-define=API_BASE_URL=$ApiBase"
    if ($LASTEXITCODE -ne 0) { throw "flutter build apk failed" }
}
finally {
    Pop-Location
}

$releases = Join-Path $root "releases"
New-Item -ItemType Directory -Force -Path $releases | Out-Null
$apkOut = Join-Path $releases ("LiaoAdmin-{0}-android.apk" -f $Version)
Copy-Item (Join-Path $staging "build\app\outputs\flutter-apk\app-release.apk") $apkOut -Force

$winRelease = Join-Path $staging "build\windows\x64\runner\Release"
$winDest = Join-Path $releases "windows\app"
if (Test-Path $winDest) { Remove-Item $winDest -Recurse -Force }
New-Item -ItemType Directory -Force -Path $winDest | Out-Null
Copy-Item (Join-Path $winRelease "*") $winDest -Recurse -Force

& powershell -ExecutionPolicy Bypass -File (Join-Path $root "windows-launcher\build_launcher.ps1") -ReleaseDir $winRelease -Version $Version
if ($LASTEXITCODE -ne 0) { throw "launcher build failed" }

Write-Output "Build complete:"
Get-ChildItem $releases -File | Select-Object Name, Length | Format-Table -AutoSize
