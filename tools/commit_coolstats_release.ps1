[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Message,
    [string]$RepositoryPath
)
$ErrorActionPreference = 'Stop'
if (-not $RepositoryPath) { $RepositoryPath = Split-Path $PSScriptRoot -Parent }
. (Join-Path $PSScriptRoot 'coolstats_release_common.ps1')
$root = Get-CgtRoot $RepositoryPath
$previous = @{}
$pinned = @{
    GIT_AUTHOR_NAME = 'coolstats'; GIT_COMMITTER_NAME = 'coolstats'
    GIT_AUTHOR_EMAIL = 'coolstats@users.noreply.github.com'
    GIT_COMMITTER_EMAIL = 'coolstats@users.noreply.github.com'
    COOLSTATS_RELEASE_GUARD = '1'
}
$messagePath = $null
try {
    foreach ($key in $pinned.Keys) {
        $previous[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
        [Environment]::SetEnvironmentVariable($key, $pinned[$key], 'Process')
    }
    $localDirectory = Join-Path $root '.local'
    New-Item -ItemType Directory -Path $localDirectory -Force | Out-Null
    $messagePath = Join-Path $localDirectory ('release-message-' + [guid]::NewGuid().ToString('N') + '.txt')
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($messagePath, $Message, $utf8)
    & (Join-Path $PSScriptRoot 'validate_coolstats_release_git.ps1') -RepositoryPath $root -RequireStaged -CommitMessagePath $messagePath | Out-Null
    $null = Invoke-CgtGit $root @('-c', 'user.name=coolstats', '-c', 'user.email=coolstats@users.noreply.github.com',
        '-c', 'commit.gpgSign=false', 'commit', '--no-gpg-sign', '--author=coolstats <coolstats@users.noreply.github.com>',
        '--file', $messagePath)
    & (Join-Path $PSScriptRoot 'validate_coolstats_release_git.ps1') -RepositoryPath $root | Out-Null
    Write-Output 'Created a guarded commit with coolstats as its only author and committer.'
} finally {
    if ($messagePath -and (Test-Path -LiteralPath $messagePath)) { Remove-Item -LiteralPath $messagePath }
    foreach ($key in $pinned.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key], 'Process') }
}
