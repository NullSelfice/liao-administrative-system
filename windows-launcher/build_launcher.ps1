# Builds the single-file Windows launcher EXE.
# Usage: .\build_launcher.ps1 -ReleaseDir <flutter windows release dir>
param(
    [Parameter(Mandatory = $true)][string]$ReleaseDir,
    [string]$Version = "1.0.0"
)
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$release = (Resolve-Path $ReleaseDir).Path
$icon = Join-Path (Split-Path -Parent $here) "app\assets\images\app_icon.ico"
$payload = Join-Path $here "payload.zip"
$outDir = Join-Path (Split-Path -Parent $here) "releases"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$outExe = Join-Path $outDir ("LiaoAdmin-{0}-win-x64.exe" -f $Version)

Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path $payload) { Remove-Item $payload -Force }
[System.IO.Compression.ZipFile]::CreateFromDirectory($release, $payload, [System.IO.Compression.CompressionLevel]::Optimal, $false)

$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { throw "csc.exe not found at $csc" }
$src = Join-Path $here "LiaoAdminLauncher.cs"
& $csc /nologo /target:winexe /optimize+ /platform:anycpu `
    "/win32icon:$icon" `
    "/resource:$payload,LiaoAdminPayload.zip" `
    /reference:System.Windows.Forms.dll /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll `
    "/out:$outExe" $src
if ($LASTEXITCODE -ne 0) { throw "csc failed with exit code $LASTEXITCODE" }
Write-Output "Built $outExe"
Get-Item $outExe | Select-Object FullName, Length | Format-List
