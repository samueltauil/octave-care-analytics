# Installs GNU Octave on Windows and verifies headless figure export.
#   powershell -ExecutionPolicy Bypass -File scripts\setup.ps1
$ErrorActionPreference = "Stop"

function Find-OctaveCli {
    $cmd = Get-Command octave-cli -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $guess = Get-ChildItem "$env:LOCALAPPDATA\Programs\GNU Octave" -Filter octave-cli.exe `
        -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($guess) { return $guess.FullName }
    return $null
}

$octave = Find-OctaveCli
if (-not $octave) {
    Write-Host "Installing GNU Octave via winget..." -ForegroundColor Cyan
    winget install --id GNU.Octave --accept-source-agreements --accept-package-agreements
    $octave = Find-OctaveCli
}

if (-not $octave) {
    Write-Error "Octave still not found. Install it manually from https://octave.org and re-run."
}

Write-Host "octave-cli: $octave" -ForegroundColor Green
& $octave --version | Select-Object -First 1

Write-Host "`nRunning the test suite..." -ForegroundColor Cyan
$repo = Split-Path $PSScriptRoot -Parent
& $octave --no-gui --norc --quiet (Join-Path $repo "tests\run_tests.m")
if ($LASTEXITCODE -ne 0) { Write-Error "Tests failed." }

Write-Host "`nReady. Set OCTAVE_BIN if the canvas extension cannot find Octave:" -ForegroundColor Green
Write-Host "  `$env:OCTAVE_BIN = `"$octave`""
