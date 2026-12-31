# Compares the installed version with the latest GitHub release. Changes nothing.
. (Join-Path $PSScriptRoot 'PackageTools.ps1')
$api = 'https://api.github.com/repos/Silencer1253/SU25A-PHONE-NAV/releases/latest'
$page = 'https://github.com/Silencer1253/SU25A-PHONE-NAV/releases/latest'
function ConvertTo-PHVersion([string]$Text) {
    if ($Text -notmatch '^[vV]?(\d{1,6}(?:\.\d{1,6}){1,3})$') { throw "Unexpected version: $Text" }
    $n = @($Matches[1].Split('.')) + @('0','0','0')
    return [version]($n[0..3] -join '.')
}
$installed = @(foreach ($folder in @(Find-PHProfileCandidates)) {
    $entry = Join-Path $folder 'Mods\tech\SU25A_PHONE\entry.lua'
    if ((Test-Path -LiteralPath $entry) -and [IO.File]::ReadAllText($entry) -match 'version\s*=\s*"([^"]+)"') {
        [pscustomobject]@{folder=$folder;version=$Matches[1]}
    }
})
if ($installed.Count -eq 0) {
    $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'package-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $installed = @([pscustomobject]@{folder='not installed, this package';version=$manifest.version})
}
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
try {
    $latest = (Invoke-RestMethod -Uri $api -Headers @{'User-Agent'='FC3-Phone-Nav'} -TimeoutSec 20).tag_name
} catch {
    Write-Host ('Could not reach GitHub: ' + $_.Exception.Message)
    Write-Host ('Check by hand: ' + $page)
    exit 1
}
$latestVersion = ConvertTo-PHVersion $latest
Write-Host ('Latest release: ' + $latest)
$outdated = $false
foreach ($item in $installed) {
    # A test build such as 1.4.0-rc.1 counts as older than release 1.4.0.
    $base, $suffix = $item.version -split '-', 2
    $mine = ConvertTo-PHVersion $base
    $note = 'up to date'
    if ($latestVersion -gt $mine -or ($suffix -and $latestVersion -eq $mine)) { $note = 'UPDATE AVAILABLE'; $outdated = $true }
    elseif ($latestVersion -lt $mine) { $note = 'newer than the latest release' }
    Write-Host ('  ' + $item.version + '  ' + $note + '  (' + $item.folder + ')')
}
if ($outdated) {
    Write-Host 'To update: close DCS, run Uninstall.cmd of the installed package, then Install.cmd of the new one.'
    Write-Host $page
    if ((Read-Host 'Open the download page now? (y/N)') -match '^\s*[yY]') { Start-Process $page }
}
