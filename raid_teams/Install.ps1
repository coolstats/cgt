[CmdletBinding(SupportsShouldProcess)]
param([string]$AddOnsPath = 'D:\World of Warcraft\_forever_\Interface\AddOns')
$ErrorActionPreference = 'Stop'
$addonSource = Join-Path $PSScriptRoot 'ForeverRaidTeams'
$runtimeFiles = @('ForeverRaidTeams.toc', 'VioletGemHD.tga') + @(Get-Content -LiteralPath (Join-Path $addonSource 'ForeverRaidTeams.toc') | Where-Object { $_ -match '^[A-Za-z][A-Za-z0-9_]*\.lua$' })
$licenseSource = Join-Path (Split-Path $PSScriptRoot -Parent) 'LICENSE'
if (-not (Test-Path -LiteralPath $licenseSource -PathType Leaf)) { throw 'Missing project LICENSE.' }
if (-not (Test-Path -LiteralPath $AddOnsPath -PathType Container)) { throw "AddOns directory does not exist: $AddOnsPath" }
foreach ($file in $runtimeFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $addonSource $file) -PathType Leaf)) { throw "Missing runtime file: $file" }
}
$resolvedAddOns = (Resolve-Path -LiteralPath $AddOnsPath).Path
$addonTarget = Join-Path $resolvedAddOns 'ForeverRaidTeams'
if ($PSCmdlet.ShouldProcess($addonTarget, 'Install Cool Guild Tools and back up the legacy GuildLookup addon')) {
    New-Item -ItemType Directory -Path $addonTarget -Force | Out-Null
    foreach ($file in $runtimeFiles) {
        Copy-Item -LiteralPath (Join-Path $addonSource $file) -Destination (Join-Path $addonTarget $file) -Force
        $sourceHash = (Get-FileHash -LiteralPath (Join-Path $addonSource $file) -Algorithm SHA256).Hash
        $targetHash = (Get-FileHash -LiteralPath (Join-Path $addonTarget $file) -Algorithm SHA256).Hash
        if ($sourceHash -ne $targetHash) { throw "Installed file mismatch: $file" }
    }
    $licenseTarget = Join-Path $addonTarget 'LICENSE'
    Copy-Item -LiteralPath $licenseSource -Destination $licenseTarget -Force
    if ((Get-FileHash -LiteralPath $licenseSource -Algorithm SHA256).Hash -ne
        (Get-FileHash -LiteralPath $licenseTarget -Algorithm SHA256).Hash) { throw 'Installed license mismatch.' }
    # Keep the existing folder and SavedVariables name. Retire only the exact old
    # addon directory, preserving every file in a workspace backup for rollback.
    $legacyPath = [System.IO.Path]::GetFullPath((Join-Path $resolvedAddOns 'GuildLookup'))
    if (Test-Path -LiteralPath $legacyPath -PathType Container) {
        $legacyItem = Get-Item -LiteralPath $legacyPath
        if ($legacyItem.FullName -ne $legacyPath -or $legacyItem.Parent.FullName -ne $resolvedAddOns.TrimEnd('\') -or
            ($legacyItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            throw 'Legacy addon is not the expected direct GuildLookup directory; refusing to move it.'
        }
        $workspaceRoot = (Resolve-Path -LiteralPath (Split-Path $PSScriptRoot -Parent)).Path
        $backupRoot = Join-Path $workspaceRoot '.backups'
        if ((Test-Path -LiteralPath $backupRoot) -and
            ((Get-Item -LiteralPath $backupRoot).Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            throw 'Backup directory is a reparse point; refusing to move the old addon there.'
        }
        New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
        $backupRoot = (Resolve-Path -LiteralPath $backupRoot).Path
        if ([System.IO.Directory]::GetParent($backupRoot).FullName -ne $workspaceRoot) {
            throw 'Backup directory resolved outside the workspace.'
        }
        $backupPath = [System.IO.Path]::GetFullPath((Join-Path $backupRoot ('GuildLookup-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))))
        if ([System.IO.Directory]::GetParent($backupPath).FullName -ne $backupRoot -or (Test-Path -LiteralPath $backupPath)) {
            throw 'Invalid or occupied legacy backup path.'
        }
        $legacyContents = @(Get-ChildItem -LiteralPath $legacyPath -Recurse -Force)
        if ($legacyContents | Where-Object { $_.Attributes -band [System.IO.FileAttributes]::ReparsePoint }) {
            throw 'Legacy addon contains a reparse point; refusing recursive backup/retirement.'
        }
        # Windows PowerShell cannot move directories across drives. Copy and
        # verify every file before retiring the exact, checked source directory.
        Copy-Item -LiteralPath $legacyPath -Destination $backupPath -Recurse -Force
        foreach ($legacyFile in $legacyContents | Where-Object { -not $_.PSIsContainer }) {
            $relativeFile = $legacyFile.FullName.Substring($legacyPath.Length).TrimStart('\')
            $backupFile = Join-Path $backupPath $relativeFile
            if ((Get-FileHash -LiteralPath $legacyFile.FullName -Algorithm SHA256).Hash -ne
                (Get-FileHash -LiteralPath $backupFile -Algorithm SHA256).Hash) {
                throw "Legacy backup mismatch: $relativeFile; old addon was not retired."
            }
        }
        $checkedLegacy = (Get-Item -LiteralPath $legacyPath)
        if ($checkedLegacy.FullName -ne $legacyPath -or $checkedLegacy.Parent.FullName -ne $resolvedAddOns.TrimEnd('\') -or
            ($checkedLegacy.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            throw 'Legacy source changed during backup; refusing retirement.'
        }
        Remove-Item -LiteralPath $legacyPath -Recurse -Force
        Write-Output "Backed up legacy GuildLookup to $backupPath"
    }
    Write-Output "Installed Cool Guild Tools to $addonTarget"
}
