[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repositoryPath = Split-Path $PSScriptRoot -Parent
& (Join-Path $repositoryPath 'tools/validate_coolstats_release_git.ps1') -RepositoryPath $repositoryPath | Out-Null
. (Join-Path $repositoryPath 'tools/coolstats_release_common.ps1')
$addonSource = Join-Path $PSScriptRoot 'ForeverRaidTeams'
$manifest = Get-Content -LiteralPath (Join-Path $addonSource 'ForeverRaidTeams.toc')
$versionLine = @($manifest | Where-Object { $_ -match '^## Version: ([0-9.]+)$' })
if ($versionLine.Count -ne 1) { throw 'Expected one release version in the manifest.' }
$version = $versionLine[0] -replace '^## Version: ', ''
$interfaceLine = @($manifest | Where-Object { $_ -match '^## Interface: [0-9]+$' })
if ($interfaceLine.Count -ne 1) { throw 'Expected one supported interface version.' }
$interfaceVersion = [int]($interfaceLine[0] -replace '^## Interface: ', '')
$changelogSource = Join-Path $PSScriptRoot 'CHANGELOG.txt'
$changelog = [System.IO.File]::ReadAllText($changelogSource)
if (($changelog -split '\r?\n')[0] -ne "Cool Guild Tools $version") {
    throw 'Update CHANGELOG.txt to match the release version before packaging.'
}
$runtimeFiles = @('ForeverRaidTeams.toc', 'VioletGemHD.tga') + @($manifest | Where-Object { $_ -match '^[A-Za-z][A-Za-z0-9_]*\.lua$' })
$archivePath = & (Join-Path $PSScriptRoot 'Build.ps1')
$archivePath = (Resolve-Path -LiteralPath $archivePath).Path

# Verify the actual upload archive against every current runtime source file.
# No installation files, SavedVariables, tests or workspace backups are shipped.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::OpenRead($archivePath)
try {
    if ($archive.Entries.Count -ne ($runtimeFiles.Count + 1)) { throw 'Unexpected release archive entry count.' }
    $hasher = [System.Security.Cryptography.SHA256]::Create()
    try {
        foreach ($file in @($runtimeFiles + 'LICENSE')) {
            $entryName = "ForeverRaidTeams/$file"
            $archiveEntries = @($archive.Entries | Where-Object { $_.FullName -ceq $entryName })
            if ($archiveEntries.Count -ne 1) { throw "Missing or duplicate archive entry: $entryName" }
            $entryStream = $archiveEntries[0].Open()
            try { $entryHash = [System.BitConverter]::ToString($hasher.ComputeHash($entryStream)).Replace('-', '') }
            finally { $entryStream.Dispose() }
            $sourcePath = if ($file -eq 'LICENSE') { Join-Path $repositoryPath 'LICENSE' } else { Join-Path $addonSource $file }
            $sourceHash = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
            if ($entryHash -ne $sourceHash) { throw "Release source mismatch: $file" }
        }
    } finally { $hasher.Dispose() }
} finally { $archive.Dispose() }

$outputDirectory = Split-Path $archivePath -Parent
$archiveName = Split-Path $archivePath -Leaf
$releaseStem = [System.IO.Path]::GetFileNameWithoutExtension($archiveName)
$notesPath = Join-Path $outputDirectory "$releaseStem-changelog.txt"
$metadataPath = Join-Path $outputDirectory "$releaseStem-release.json"
$checksumPath = Join-Path $outputDirectory "$releaseStem-SHA256SUMS.txt"
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($notesPath, $changelog, $utf8)
$archiveHash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
$metadata = [ordered]@{
    project = 'Cool Guild Tools'
    author = 'coolstats'
    version = $version
    releaseName = "Cool Guild Tools $version"
    tagName = "v$version"
    releaseType = 'release'
    game = 'World of Warcraft'
    flavor = 'forever'
    interface = $interfaceVersion
    archive = $archiveName
    sha256 = $archiveHash
    changelog = (Split-Path $notesPath -Leaf)
    runtimeFileCount = $runtimeFiles.Count
    packageFileCount = $runtimeFiles.Count + 1
}
[System.IO.File]::WriteAllText($metadataPath, ($metadata | ConvertTo-Json) + "`n", $utf8)
$checksums = foreach ($path in @($archivePath, $notesPath, $metadataPath)) {
    $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hash  $(Split-Path $path -Leaf)"
}
[System.IO.File]::WriteAllText($checksumPath, ($checksums -join "`n") + "`n", $utf8)
foreach ($assetPath in @($archivePath, $notesPath, $metadataPath, $checksumPath)) {
    Assert-CgtAssetPrivacy $repositoryPath $assetPath
}
Write-Output "Verified $($runtimeFiles.Count) runtime files, MIT license and public identity metadata for Cool Guild Tools $version."
Write-Output $archivePath
Write-Output $notesPath
Write-Output $metadataPath
Write-Output $checksumPath
