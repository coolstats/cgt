[CmdletBinding()]
param(
    [string]$RepositoryPath,
    [string]$TagName
)
$ErrorActionPreference = 'Stop'
if (-not $RepositoryPath) { $RepositoryPath = Split-Path $PSScriptRoot -Parent }
. (Join-Path $PSScriptRoot 'coolstats_release_common.ps1')
$root = Get-CgtRoot $RepositoryPath
if ($TagName -and $TagName -notmatch '^v[0-9]+\.[0-9]+\.[0-9]+$') { throw 'Unexpected release tag format.' }
$oldGuard = [Environment]::GetEnvironmentVariable('COOLSTATS_RELEASE_GUARD', 'Process')
try {
    $env:COOLSTATS_RELEASE_GUARD = '1'
    & (Join-Path $PSScriptRoot 'validate_coolstats_release_git.ps1') -RepositoryPath $root -RequireClean -CheckRemote | Out-Null
    $pushArguments = @('push', '--porcelain', '--atomic', 'origin', 'refs/heads/main:refs/heads/main')
    if ($TagName) {
        $tagType = @(Invoke-CgtGit $root @('cat-file', '-t', ('refs/tags/' + $TagName)))
        $tagTarget = @(Invoke-CgtGit $root @('rev-parse', ($TagName + '^{}')))
        $head = @(Invoke-CgtGit $root @('rev-parse', 'HEAD'))
        if ($tagType.Count -ne 1 -or $tagType[0] -ne 'tag' -or $tagTarget[0] -cne $head[0]) {
            throw 'Release tag must be annotated and point to the validated main HEAD.'
        }
        $pushArguments += ('refs/tags/' + $TagName + ':refs/tags/' + $TagName)
    }
    $null = Invoke-CgtGit $root $pushArguments
    & (Join-Path $PSScriptRoot 'validate_coolstats_release_git.ps1') -RepositoryPath $root -RequireClean -CheckRemote | Out-Null
    Write-Output 'Pushed the validated main branch and requested tag through the verified coolstats account.'
} finally {
    [Environment]::SetEnvironmentVariable('COOLSTATS_RELEASE_GUARD', $oldGuard, 'Process')
}
