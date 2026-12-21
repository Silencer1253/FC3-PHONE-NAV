param([string]$SavedGamesDcs)
. (Join-Path $PSScriptRoot 'PackageTools.ps1')
Assert-PHClosed
$dcsProfile = Get-PHProfile $SavedGamesDcs
$stateRoot = Join-Path $dcsProfile '.SU25PHONE-Package'
$receiptPath = Join-Path $stateRoot 'install.json'
if (-not (Test-Path -LiteralPath $receiptPath)) { throw 'No installer receipt found. Use the manual removal instructions for a manual installation.' }
$receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($receipt.profile -ne $dcsProfile) { throw 'The receipt belongs to a different profile.' }
$records = @($receipt.files)
# Do not overwrite changes made after installation; preflight before restoring.
foreach ($entry in $records) {
    if (-not (Test-PHInside $entry.path $dcsProfile) -or -not (Test-PHInside $entry.backup $stateRoot)) { throw 'Invalid receipt path.' }
    if (-not (Test-Path -LiteralPath $entry.path) -or (Get-PHHash $entry.path) -ne $entry.installedHash) { throw "File changed since installation: $($entry.path). No files removed; inspect and back it up first." }
    if ($entry.wasPresent -and -not (Test-Path -LiteralPath $entry.backup)) { throw 'An original-file backup is missing.' }
}
Restore-PHFiles $records
# Remove now-empty folders only (a user phone_user.lua / geometry_user.lua is kept).
foreach ($root in @((Join-Path $dcsProfile 'Mods\tech\SU25A_PHONE'),(Join-Path $dcsProfile 'InputCommands\Su-25A'))) {
    if (Test-Path -LiteralPath $root) {
        foreach ($dir in @(Get-ChildItem -LiteralPath $root -Directory -Recurse | Sort-Object { $_.FullName.Length } -Descending)) {
            if (-not (Get-ChildItem -LiteralPath $dir.FullName -Force)) { Remove-Item -LiteralPath $dir.FullName -Force }
        }
        if (-not (Get-ChildItem -LiteralPath $root -Force)) { Remove-Item -LiteralPath $root -Force }
    }
}
Rename-Item -LiteralPath $receiptPath -NewName ('uninstalled_' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '.json')
Write-Host 'Removed Su-25A Phone Nav and restored the files present before this installer ran.'
Write-Host 'Quaggles is a shared dependency and was retained. Personal bindings and logs were not removed.'
Write-Host 'Your alignment file Config\SU25A_PHONE_calibration.lua was kept; delete it by hand if no longer needed.'
