function Find-GMod([string]$Requested, [string]$SavedPath) {
    $candidates = [System.Collections.Generic.List[string]]::new()
    if ($Requested) { $candidates.Add($Requested) }
    if ($SavedPath -and (Test-Path -LiteralPath $SavedPath)) {
        $saved = (Get-Content -LiteralPath $SavedPath -Raw).Trim()
        if ($saved) { $candidates.Add($saved) }
    }
    $steamRoots = [System.Collections.Generic.List[string]]::new()
    foreach ($key in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam')) {
        $item = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
        if ($item.SteamPath) { $steamRoots.Add($item.SteamPath) }
        if ($item.InstallPath) { $steamRoots.Add($item.InstallPath) }
    }
    if (${env:ProgramFiles(x86)}) { $steamRoots.Add((Join-Path ${env:ProgramFiles(x86)} 'Steam')) }
    if ($env:ProgramFiles) { $steamRoots.Add((Join-Path $env:ProgramFiles 'Steam')) }
    foreach ($steam in ($steamRoots | Select-Object -Unique)) {
        $candidates.Add((Join-Path $steam 'steamapps\common\GarrysMod\garrysmod'))
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            $raw = Get-Content -LiteralPath $vdf -Raw
            foreach ($match in [regex]::Matches($raw, '"path"\s*"([^"]+)"')) {
                $library = $match.Groups[1].Value.Replace('\\', '\')
                $candidates.Add((Join-Path $library 'steamapps\common\GarrysMod\garrysmod'))
            }
        }
    }
    foreach ($candidate in ($candidates | Select-Object -Unique)) {
        foreach ($path in @($candidate, (Join-Path $candidate 'garrysmod'))) {
            if ((Test-Path -LiteralPath (Join-Path $path 'gameinfo.txt') -PathType Leaf) -and
                (Test-Path -LiteralPath (Join-Path $path 'addons') -PathType Container)) {
                return (Resolve-Path -LiteralPath $path).Path
            }
        }
    }
    $manual = Read-Host 'Enter the full GarrysMod or garrysmod folder path'
    if (-not $manual) { throw 'GarrysMod folder was not found.' }
    $manual = $manual.Trim().Trim('"')
    foreach ($path in @($manual, (Join-Path $manual 'garrysmod'))) {
        if ((Test-Path -LiteralPath (Join-Path $path 'gameinfo.txt') -PathType Leaf) -and
            (Test-Path -LiteralPath (Join-Path $path 'addons') -PathType Container)) {
            return (Resolve-Path -LiteralPath $path).Path
        }
    }
    throw 'Invalid GarrysMod game directory.'
}
