[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$TagName,
    [string]$RepositoryPath
)
$ErrorActionPreference = 'Stop'
if (-not $RepositoryPath) { $RepositoryPath = Split-Path $PSScriptRoot -Parent }
. (Join-Path $PSScriptRoot 'coolstats_release_common.ps1')
$root = Get-CgtRoot $RepositoryPath
$versionLine = @(Get-Content -LiteralPath (Join-Path $root 'raid_teams/ForeverRaidTeams/ForeverRaidTeams.toc') |
    Where-Object { $_ -match '^## Version: ([0-9.]+)$' })
if ($versionLine.Count -ne 1 -or $TagName -cne ('v' + ($versionLine[0] -replace '^## Version: ', ''))) {
    throw 'Release tag must match the addon manifest version.'
}
$previous = @{}
$pinned = @{
    GIT_AUTHOR_NAME = 'coolstats'; GIT_COMMITTER_NAME = 'coolstats'
    GIT_AUTHOR_EMAIL = 'coolstats@users.noreply.github.com'
    GIT_COMMITTER_EMAIL = 'coolstats@users.noreply.github.com'
    COOLSTATS_RELEASE_GUARD = '1'
}
try {
    foreach ($key in $pinned.Keys) {
        $previous[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
        [Environment]::SetEnvironmentVariable($key, $pinned[$key], 'Process')
    }
    & (Join-Path $PSScriptRoot 'validate_coolstats_release_git.ps1') -RepositoryPath $root -RequireClean -CheckRemote | Out-Null
    $null = Invoke-CgtGit $root @('-c', 'user.name=coolstats', '-c', 'user.email=coolstats@users.noreply.github.com',
        '-c', 'tag.gpgSign=false', 'tag', '--annotate', '--no-sign', '--message', ('Cool Guild Tools ' + $TagName), $TagName)
    & (Join-Path $PSScriptRoot 'validate_coolstats_release_git.ps1') -RepositoryPath $root -RequireClean | Out-Null
    Write-Output ('Created guarded annotated tag ' + $TagName + ' as coolstats.')
} finally {
    foreach ($key in $pinned.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key], 'Process') }
}
