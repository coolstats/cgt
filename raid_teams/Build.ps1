[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$addonSource = Join-Path $PSScriptRoot 'ForeverRaidTeams'
$runtimeFiles = @('ForeverRaidTeams.toc', 'VioletGemHD.tga') + @(Get-Content -LiteralPath (Join-Path $addonSource 'ForeverRaidTeams.toc') | Where-Object { $_ -match '^[A-Za-z][A-Za-z0-9_]*\.lua$' })
$outputDirectory = Join-Path (Split-Path $PSScriptRoot -Parent) 'dist'
$licenseSource = Join-Path (Split-Path $PSScriptRoot -Parent) 'LICENSE'
if (-not (Test-Path -LiteralPath $licenseSource -PathType Leaf)) { throw 'Missing project LICENSE.' }
foreach ($file in $runtimeFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $addonSource $file) -PathType Leaf)) { throw "Missing runtime file: $file" }
}
$manifest = Get-Content -LiteralPath (Join-Path $addonSource 'ForeverRaidTeams.toc')
$versionLine = $manifest | Where-Object { $_ -match '^## Version: ([0-9.]+)$' }
if (-not $versionLine) { throw 'Missing version in manifest' }
$version = $versionLine -replace '^## Version: ', ''
New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
$archivePath = Join-Path $outputDirectory "CoolGuildTools-$version.zip"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stream = [System.IO.File]::Open($archivePath, [System.IO.FileMode]::Create)
try {
    $archive = New-Object System.IO.Compression.ZipArchive($stream, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $runtimeFiles) {
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive, (Join-Path $addonSource $file), "ForeverRaidTeams/$file") | Out-Null
        }
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $archive, $licenseSource, 'ForeverRaidTeams/LICENSE') | Out-Null
    } finally { $archive.Dispose() }
} finally { $stream.Dispose() }
Write-Output $archivePath
