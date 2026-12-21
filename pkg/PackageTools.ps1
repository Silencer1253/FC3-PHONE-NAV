$ErrorActionPreference = 'Stop'
function Get-PHFullPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { throw 'A directory is required.' }
    $result = [IO.Path]::GetFullPath($Path.Trim().Trim('"')).TrimEnd([char[]]'\/')
    if ($result.Length -lt 6) { throw 'Refusing a drive root or ambiguous directory.' }
    return $result
}
function Test-PHInside([string]$Path, [string]$Root) {
    $full = [IO.Path]::GetFullPath($Path)
    return $full.StartsWith(([IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase)
}
function Assert-PHClosed {
    if (Get-Process -Name DCS -ErrorAction SilentlyContinue) { throw 'Close DCS before installing or uninstalling.' }
}
# Saved Games\DCS* folders that look like an active profile (contain Config).
function Find-PHProfileCandidates {
    $found = New-Object Collections.ArrayList
    $roots = New-Object Collections.ArrayList
    try {
        $shell = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{4C5C32FF-BB9D-43b0-B5B4-2D72E54EAAA4}'
        if ($shell) { [void]$roots.Add([Environment]::ExpandEnvironmentVariables($shell)) }
    } catch {}
    if ($env:USERPROFILE) { [void]$roots.Add((Join-Path $env:USERPROFILE 'Saved Games')) }
    foreach ($root in @($roots | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($dir in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
            if ($dir.Name -match '^DCS(?:\..+)?$' -and (Test-Path -LiteralPath (Join-Path $dir.FullName 'Config'))) { [void]$found.Add($dir.FullName) }
        }
    }
    return @($found | Select-Object -Unique)
}
# DCS game folders from the standalone registry keys and Steam libraries.
function Find-PHInstallCandidates {
    $found = New-Object Collections.ArrayList
    foreach ($key in @('HKCU:\Software\Eagle Dynamics\DCS World','HKCU:\Software\Eagle Dynamics\DCS World OpenBeta')) {
        try {
            $p = (Get-ItemProperty -LiteralPath $key -Name Path -ErrorAction Stop).Path
            if ($p) { [void]$found.Add($p.TrimEnd('\')) }
        } catch {}
    }
    try {
        $steam = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction Stop).SteamPath
        if ($steam) {
            $libraries = New-Object Collections.ArrayList
            [void]$libraries.Add($steam.Replace('/','\'))
            $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) { [void]$libraries.Add($m.Groups[1].Value.Replace('\\','\')) }
            }
            foreach ($lib in $libraries) { [void]$found.Add((Join-Path $lib 'steamapps\common\DCSWorld')) }
        }
    } catch {}
    return @($found | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'Scripts\Input\Data.lua') } | Select-Object -Unique)
}
# Prompt with detected candidates: Enter = first candidate, a number picks one.
function Read-PHChoice([string]$Prompt, [string]$Example, $Candidates) {
    $list = @($Candidates)
    if ($list.Count -gt 0) {
        Write-Host 'Detected:'
        for ($i = 0; $i -lt $list.Count; $i++) { Write-Host ('  [' + ($i + 1) + '] ' + $list[$i]) }
        $answer = Read-Host ($Prompt + ' (Enter = [1], a number, or a full path)')
        if ([string]::IsNullOrWhiteSpace($answer)) { return $list[0] }
        if ($answer.Trim() -match '^\d+$') {
            $n = [int]$answer.Trim()
            if ($n -ge 1 -and $n -le $list.Count) { return $list[$n - 1] }
        }
        return $answer
    }
    Write-Host ('Example: ' + $Example)
    return (Read-Host $Prompt)
}
function Get-PHProfile([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) {
        $Path = Read-PHChoice 'Enter the DCS Saved Games profile directory' 'C:\Users\YourName\Saved Games\DCS or DCS.openbeta' (Find-PHProfileCandidates)
    }
    $full = Get-PHFullPath $Path
    if ((Split-Path $full -Leaf) -notmatch '^DCS(?:\..+)?$') { throw 'Choose the DCS profile folder (DCS, DCS.openbeta, or DCS.custom), not Saved Games itself.' }
    if (Test-Path -LiteralPath (Join-Path $full 'bin\DCS.exe')) { throw 'This is the game installation folder. Choose Saved Games\DCS instead.' }
    return $full
}
function Get-PHHash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function Write-PHJson([string]$Path, $Value) {
    [IO.File]::WriteAllText($Path, ($Value | ConvertTo-Json -Depth 30), (New-Object Text.UTF8Encoding($false)))
}
function Get-PHPackage([string]$Root) {
    $manifest = Get-Content -LiteralPath (Join-Path $Root 'package-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($entry in $manifest.files) {
        $path = Join-Path $Root $entry.path
        if (-not (Test-PHInside $path $Root) -or -not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing or invalid package file: $($entry.path)" }
        if ((Get-PHHash $path) -ne $entry.sha256) { throw "Package integrity check failed: $($entry.path)" }
    }
    return $manifest
}
function Restore-PHFiles($Records) {
    for ($i=$Records.Count-1; $i -ge 0; $i--) {
        $entry=$Records[$i]
        if ($entry.wasPresent) { Copy-Item -LiteralPath $entry.backup -Destination $entry.path -Force }
        elseif (Test-Path -LiteralPath $entry.path) { Remove-Item -LiteralPath $entry.path -Force }
    }
}
