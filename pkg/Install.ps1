param([string]$SavedGamesDcs, [string]$DcsInstall)
. (Join-Path $PSScriptRoot 'PackageTools.ps1')
Assert-PHClosed
$package = Get-PHPackage $PSScriptRoot
$dcsProfile = Get-PHProfile $SavedGamesDcs
if ([string]::IsNullOrWhiteSpace($DcsInstall)) {
    $DcsInstall = Read-PHChoice 'Enter the DCS game installation directory (for the Quaggles input dependency)' 'D:\DCS World' (Find-PHInstallCandidates)
}
$game = Get-PHFullPath $DcsInstall
if (-not (Test-Path -LiteralPath (Join-Path $game 'Scripts\Input\Data.lua'))) { throw 'The DCS installation directory must contain Scripts\Input\Data.lua.' }
if (-not ((Test-Path -LiteralPath (Join-Path $game 'bin\DCS.exe')) -or (Test-Path -LiteralPath (Join-Path $game 'bin-mt\DCS.exe')))) { throw 'No DCS.exe found under bin or bin-mt.' }
$stateRoot = Join-Path $dcsProfile '.SU25PHONE-Package'
$receiptPath = Join-Path $stateRoot 'install.json'
if (Test-Path -LiteralPath $receiptPath) {
    $old = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($old.version -ne $package.version) { throw 'Another packaged version is installed. Uninstall it first to preserve its backup.' }
    foreach ($entry in $old.files) {
        if (-not (Test-PHInside $entry.path $dcsProfile) -or -not (Test-Path -LiteralPath $entry.path) -or (Get-PHHash $entry.path) -ne $entry.installedHash) { throw 'The existing installation has changed. Inspect it before reinstalling.' }
    }
    Write-Host 'This package version is already installed. No files changed.'
    return
}
# A pre-merged table belongs to the user. Never replace or uninstall it.
$preserved = @{}
$merged = @{}
$payload = @($package.files | Where-Object { $_.path.StartsWith('SavedGames/') })
foreach ($entry in $payload) {
    $relative = $entry.path.Substring('SavedGames/'.Length)
    $target = Join-Path $dcsProfile $relative
    if (-not (Test-PHInside $target $dcsProfile)) { throw 'Invalid payload destination.' }
    if ($relative.StartsWith('InputCommands/') -and (Test-Path -LiteralPath $target)) {
        if ((Get-PHHash $target) -ne $entry.sha256) {
            $stock = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $entry.path)).Replace("`r",'')
            $current = [IO.File]::ReadAllText($target).Replace("`r",'')
            $start = $stock.IndexOf('{down=')
            $end = $stock.LastIndexOf('    },')
            if ($relative -match '^InputCommands/MiG-29/Input/mig-29c/(keyboard|joystick)/default\.lua$' -and
                (Get-PHHash $target) -eq '15791808f8bc59ec4e13e466f7bbd4ebb0bf7603943b7c55b60c07c80f46962d') {
                $sa = [IO.File]::ReadAllText($target)
                $body = $stock.Substring($stock.IndexOf('keyCommands = {') + 'keyCommands = {'.Length)
                $merged[$target] = $sa.Insert($sa.LastIndexOf('    },'), $body.Substring(0,$body.LastIndexOf('    },')))
                continue
            }
            if ($start -ge 0 -and $end -gt $start -and $current.Contains($stock.Substring($start,$end-$start).Trim())) {
                $preserved[$target] = $true
                Write-Host "Keeping existing merged phone commands in $target"
                continue
            }
            throw "Custom input table found at $target. No changes made. Merge the phone keyCommands first. See README_FIRST.txt."

        }
    }
}
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$backup = Join-Path $stateRoot ('backups\' + $stamp)
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$records = New-Object Collections.ArrayList
$injector = Join-Path $game 'Scripts\Hooks\QuagglesInputCommandInjector.lua'
$injectorCreated = $false
try {
    foreach ($entry in $payload) {
        $relative = $entry.path.Substring('SavedGames/'.Length)
        $target = Join-Path $dcsProfile $relative
        if ($preserved.ContainsKey($target)) { continue }
        $exists = Test-Path -LiteralPath $target
        $beforePath = Join-Path $backup ('file_' + $records.Count + '.bin')
        if ($exists) { Copy-Item -LiteralPath $target -Destination $beforePath }
        New-Item -ItemType Directory -Path (Split-Path $target -Parent) -Force | Out-Null
        $record = [pscustomobject]@{path=$target;wasPresent=[bool]$exists;existed=[bool]$exists;backup=$beforePath;installedHash=$entry.sha256}
        [void]$records.Add($record)
        if ($merged.ContainsKey($target)) {
            if ((Get-PHHash $beforePath) -ne '15791808f8bc59ec4e13e466f7bbd4ebb0bf7603943b7c55b60c07c80f46962d') { throw 'SA input changed during install.' }
            [IO.File]::WriteAllText($target,$merged[$target],[Text.UTF8Encoding]::new($false))
            $record.installedHash = Get-PHHash $target
        } else {
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot $entry.path) -Destination $target -Force
        }
    }
    if (-not (Test-Path -LiteralPath $injector)) {
        New-Item -ItemType Directory -Path (Split-Path $injector -Parent) -Force | Out-Null
        $injectorCreated = $true
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'DCSWorld\Scripts\Hooks\QuagglesInputCommandInjector.lua') -Destination $injector
    }
    $receipt = [pscustomobject]@{version=$package.version;profile=$dcsProfile;files=@($records.ToArray());backup=$backup;sharedInjector=$injector;sharedInjectorInstalled=$injectorCreated}
    Write-PHJson $receiptPath $receipt
} catch {
    if (Test-Path -LiteralPath $receiptPath) { Remove-Item -LiteralPath $receiptPath -Force }
    Restore-PHFiles @($records | ForEach-Object { [pscustomobject]@{path=$_.path;wasPresent=$_.existed;backup=$_.backup} })
    if ($injectorCreated -and (Test-Path -LiteralPath $injector)) { Remove-Item -LiteralPath $injector -Force }
    throw
}
Write-Host ('Installed FC3 Phone Nav ' + $package.version)
Write-Host ('Profile: ' + $dcsProfile)
Write-Host ('Backups: ' + $backup)
if (-not $injectorCreated) {
    # Shared with other mods: an existing copy is never replaced, only reported.
    $bundled = Join-Path $PSScriptRoot 'DCSWorld\Scripts\Hooks\QuagglesInputCommandInjector.lua'
    $versions = @(foreach ($file in @($injector, $bundled)) {
        if ([IO.File]::ReadAllText($file) -match "quagglesVersion\s*=\s*'([^']+)'") { $Matches[1] } else { 'unknown' }
    })
    if ($versions[0] -ne $versions[1]) {
        Write-Host ('Note: the existing Quaggles injector (version ' + $versions[0] + ') was kept. This package includes ' + $versions[1] + '.')
        Write-Host ('If yours is older, update it by replacing ' + $injector)
        Write-Host ('with ' + $bundled)
    }
}
Write-Host 'Bind FC3 Phone or Su-25A Phone under Options > Controls. See README_FIRST.txt.'
