param([string]$GameDir)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'find_gmod.ps1')
try {
    $saved = Join-Path $PSScriptRoot 'bridge\gmod_path.txt'
    $game = Find-GMod $GameDir $saved
    $destination = Join-Path $game 'addons\pywire'
    $source = Join-Path $PSScriptRoot 'addon'
    Write-Host "GarrysMod: $game"
    Write-Host "Install to: $destination"
    if (Test-Path -LiteralPath $destination) {
        if ((Read-Host 'PyWire already exists. Overwrite its files? [y/N]') -notmatch '^[yY]$') {
            Write-Host 'Cancelled.'
            exit 0
        }
    }
    else {
        if ((Read-Host 'Install PyWire into this directory? [Y/n]') -match '^[nN]$') {
            Write-Host 'Cancelled.'
            exit 0
        }
    }
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    Copy-Item -Path (Join-Path $source '*') -Destination $destination -Recurse -Force
    Set-Content -LiteralPath $saved -Value $game -Encoding UTF8
    Write-Host ''
    Write-Host 'PyWire Core 2.0 installed. Close the old bridge, start the NEW START_BRIDGE.bat, then launch or restart GMod.' -ForegroundColor Green
    Write-Host 'A portable CPython runtime is included. If it cannot start, install Python 3.10+ from https://www.python.org/downloads/'
}
catch {
    Write-Host "Installation failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
