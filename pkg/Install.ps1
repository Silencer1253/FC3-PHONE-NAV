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
if (-not (Test-Path -LiteralPath (Join-Path $game 'Mods\aircraft\Su-25A'))) { Write-Host 'Note: Mods\aircraft\Su-25A was not found in this game folder; the phone only appears in the Flaming Cliffs Su-25A.' }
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
# Preflight every input conflict before making any changes.
$payload = @($package.files | Where-Object { $_.path.StartsWith('SavedGames/') })
foreach ($entry in $payload) {
    $relative = $entry.path.Substring('SavedGames/'.Length)
    $target = Join-Path $dcsProfile $relative
    if (-not (Test-PHInside $target $dcsProfile)) { throw 'Invalid payload destination.' }
    if ($relative.StartsWith('InputCommands/') -and (Test-Path -LiteralPath $target)) {
        if ((Get-PHHash $target) -ne $entry.sha256) {
            throw "Custom input commands already exist: $target . No files changed. Merge the Su-25A Phone commands into it using the manual instructions."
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
        $exists = Test-Path -LiteralPath $target
        $beforePath = Join-Path $backup ('file_' + $records.Count + '.bin')
        if ($exists) { Copy-Item -LiteralPath $target -Destination $beforePath }
        New-Item -ItemType Directory -Path (Split-Path $target -Parent) -Force | Out-Null
        $record = [pscustomobject]@{path=$target;wasPresent=[bool]$exists;existed=[bool]$exists;backup=$beforePath;installedHash=$entry.sha256}
        [void]$records.Add($record)
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $entry.path) -Destination $target -Force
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
Write-Host ('Installed Su-25A Phone Nav ' + $package.version)
Write-Host ('Profile: ' + $dcsProfile)
Write-Host ('Backups: ' + $backup)
Write-Host 'Start DCS, choose the Su-25A, and bind the "Su-25A Phone" commands (Options > Controls).'
Write-Host 'First flight: look below the ASP-17 sight. If the phone is not where you want it, use the CAL keys (see the guide).'
Write-Host 'No Export.lua, hooks, autoexec.cfg or extra API permissions are installed. Existing Quaggles versions are preserved.'
