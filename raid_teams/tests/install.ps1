[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$workspaceRoot = Split-Path $projectRoot -Parent
$fixtureRoot = Join-Path $workspaceRoot ('.reference\merged-install-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$fixtureAddOns = Join-Path $fixtureRoot 'AddOns'
$legacy = Join-Path $fixtureAddOns 'GuildLookup'
New-Item -ItemType Directory -Path (Join-Path $legacy 'Media') -Force | Out-Null
Set-Content -LiteralPath (Join-Path $legacy 'GuildLookup.toc') -Value '## Version: legacy-fixture'
Set-Content -LiteralPath (Join-Path $legacy 'Native.lua') -Value 'legacy source sentinel'
Set-Content -LiteralPath (Join-Path $legacy 'Media\sentinel.txt') -Value 'nested legacy asset'
$saved = Join-Path $fixtureRoot 'ForeverRaidTeamsDB.lua'
Set-Content -LiteralPath $saved -Value 'existing saved-data sentinel'
$savedHash = (Get-FileHash -LiteralPath $saved -Algorithm SHA256).Hash
$installer = Join-Path $projectRoot 'Install.ps1'
& $installer -AddOnsPath $fixtureAddOns -WhatIf
if (-not (Test-Path -LiteralPath $legacy) -or (Test-Path -LiteralPath (Join-Path $fixtureAddOns 'ForeverRaidTeams'))) {
    throw 'WhatIf changed the fixture installation.'
}
$result = @(& $installer -AddOnsPath $fixtureAddOns)
if (Test-Path -LiteralPath $legacy) { throw 'Legacy addon still loads after consolidation.' }
$backupLine = $result | Where-Object { $_ -like 'Backed up legacy GuildLookup to *' }
if (-not $backupLine) { throw 'Installer did not report its verified backup.' }
$backupPath = $backupLine.Substring('Backed up legacy GuildLookup to '.Length)
if ((Get-Content -LiteralPath (Join-Path $backupPath 'Native.lua') -Raw).Trim() -ne 'legacy source sentinel' -or
    (Get-Content -LiteralPath (Join-Path $backupPath 'Media\sentinel.txt') -Raw).Trim() -ne 'nested legacy asset') {
    throw 'Legacy backup did not preserve the source and nested assets.'
}
if ((Get-FileHash -LiteralPath $saved -Algorithm SHA256).Hash -ne $savedHash) { throw 'Saved data was changed.' }
$source = Join-Path $projectRoot 'ForeverRaidTeams'
$manifest = Get-Content -LiteralPath (Join-Path $source 'ForeverRaidTeams.toc')
$files = @('ForeverRaidTeams.toc', 'VioletGemHD.tga') + @($manifest | Where-Object { $_ -match '^[A-Za-z][A-Za-z0-9_]*\.lua$' })
foreach ($file in $files) {
    if ((Get-FileHash -LiteralPath (Join-Path $source $file) -Algorithm SHA256).Hash -ne
        (Get-FileHash -LiteralPath (Join-Path (Join-Path $fixtureAddOns 'ForeverRaidTeams') $file) -Algorithm SHA256).Hash) {
        throw "Combined runtime mismatch: $file"
    }
}
if ((Get-FileHash -LiteralPath (Join-Path $workspaceRoot 'LICENSE')).Hash -ne
    (Get-FileHash -LiteralPath (Join-Path $fixtureAddOns 'ForeverRaidTeams/LICENSE')).Hash) {
    throw 'Installation did not preserve the project license.'
}
# Keep the reviewed test backup with the fixture, away from real installation backups.
$checkedBackup = Get-Item -LiteralPath $backupPath
if ($checkedBackup.Parent.FullName -ne (Join-Path $workspaceRoot '.backups') -or
    -not $checkedBackup.Name.StartsWith('GuildLookup-') -or
    [System.IO.Directory]::GetParent($fixtureRoot).FullName -ne (Join-Path $workspaceRoot '.reference')) {
    throw 'Unexpected fixture backup paths; refusing to relocate the test backup.'
}
Move-Item -LiteralPath $backupPath -Destination (Join-Path $fixtureRoot 'LegacyBackup')
Write-Output "PASS installer: WhatIf, $($files.Count) runtime hashes, verified recursive legacy backup, single active addon, preserved saved data. Fixture: $fixtureRoot"
