[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$workspaceRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$fixture = Join-Path $workspaceRoot ('.reference/release-guards-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $fixture 'tools/git-hooks') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $fixture 'raid_teams/ForeverRaidTeams') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $fixture '.local') -Force | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)
foreach ($name in @('coolstats_release_common.ps1', 'validate_coolstats_release_git.ps1', 'commit_coolstats_release.ps1')) {
    Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) $name) -Destination (Join-Path $fixture ('tools/' + $name))
}
foreach ($name in @('pre-commit', 'commit-msg', 'pre-push')) {
    Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) ('git-hooks/' + $name)) -Destination (Join-Path $fixture ('tools/git-hooks/' + $name))
}
[System.IO.File]::WriteAllText((Join-Path $fixture '.gitignore'), ('/SAFE.md', '/AGENTS.md', '/.local/' -join [char]10), $utf8)
[System.IO.File]::WriteAllText((Join-Path $fixture 'SAFE.md'), 'PrivateIdentityPatterns: (?i)PRIVATE_TEST_MARKER', $utf8)
[System.IO.File]::WriteAllText((Join-Path $fixture 'AGENTS.md'), 'Local fixture instructions.', $utf8)
[System.IO.File]::WriteAllText((Join-Path $fixture 'README.txt'), 'Public fixture content.', $utf8)
[System.IO.File]::WriteAllText((Join-Path $fixture 'raid_teams/ForeverRaidTeams/ForeverRaidTeams.toc'), '## Author: coolstats', $utf8)
$null = & git init --initial-branch=main $fixture 2>$null
if ($LASTEXITCODE -ne 0) { throw 'Fixture initialization failed.' }
. (Join-Path $fixture 'tools/coolstats_release_common.ps1')
$null = Invoke-CgtGit $fixture @('remote', 'add', 'origin', 'https://github.com/coolstats/cgt.git')
foreach ($pair in @(
    @('user.name', 'coolstats'), @('user.email', 'coolstats@users.noreply.github.com'),
    @('credential.username', 'coolstats'), @('core.hooksPath', 'tools/git-hooks'),
    @('core.excludesFile', '.git/info/exclude'), @('core.autocrlf', 'false')
)) { $null = Invoke-CgtGit $fixture @('config', '--local', $pair[0], $pair[1]) }
$null = Invoke-CgtGit $fixture @('add', '--', '.gitignore', 'README.txt', 'raid_teams', 'tools')
$validator = Join-Path $fixture 'tools/validate_coolstats_release_git.ps1'
$checks = 0
function Expect-Blocked {
    param([scriptblock]$Action, [string]$Reason)
    $blocked = $false
    try { & $Action | Out-Null } catch { $blocked = $true }
    if (-not $blocked) { throw ('Guard failed to block ' + $Reason) }
    $script:checks++
}
& $validator -RepositoryPath $fixture -RequireStaged | Out-Null
$checks++
$null = Invoke-CgtGit $fixture @('remote', 'set-url', 'origin', 'https://github.com/coolstats/not-this-project.git')
Expect-Blocked { & $validator -RepositoryPath $fixture } 'an incorrect origin'
$null = Invoke-CgtGit $fixture @('remote', 'set-url', 'origin', 'https://github.com/coolstats/cgt.git')
$null = Invoke-CgtGit $fixture @('config', '--local', 'user.name', 'blocked')
Expect-Blocked { & $validator -RepositoryPath $fixture } 'an unapproved local identity'
$null = Invoke-CgtGit $fixture @('config', '--local', 'user.name', 'coolstats')
$previousCommitter = [Environment]::GetEnvironmentVariable('GIT_COMMITTER_NAME', 'Process')
try {
    $env:GIT_COMMITTER_NAME = 'blocked'
    Expect-Blocked { & $validator -RepositoryPath $fixture } 'an environment identity override'
} finally { [Environment]::SetEnvironmentVariable('GIT_COMMITTER_NAME', $previousCommitter, 'Process') }
[System.IO.File]::WriteAllText((Join-Path $fixture 'README.txt'), 'PRIVATE_TEST_MARKER', $utf8)
$null = Invoke-CgtGit $fixture @('add', '--', 'README.txt')
Expect-Blocked { & $validator -RepositoryPath $fixture } 'private text in the staged snapshot'
[System.IO.File]::WriteAllText((Join-Path $fixture 'README.txt'), 'Public fixture content.', $utf8)
$null = Invoke-CgtGit $fixture @('add', '--', 'README.txt')
$null = Invoke-CgtGit $fixture @('add', '--force', '--', 'SAFE.md')
Expect-Blocked { & $validator -RepositoryPath $fixture } 'a forced addition of private instructions'
$null = Invoke-CgtGit $fixture @('rm', '--cached', '--', 'SAFE.md')
$fixtureToc = Join-Path $fixture 'raid_teams/ForeverRaidTeams/ForeverRaidTeams.toc'
[System.IO.File]::WriteAllText($fixtureToc, '## Author: blocked', $utf8)
$null = Invoke-CgtGit $fixture @('add', '--', 'raid_teams')
Expect-Blocked { & $validator -RepositoryPath $fixture } 'unapproved addon Author metadata'
[System.IO.File]::WriteAllText($fixtureToc, '## Author: coolstats', $utf8)
$null = Invoke-CgtGit $fixture @('add', '--', 'raid_teams')
$messagePath = Join-Path $fixture '.local/message.txt'
[System.IO.File]::WriteAllText($messagePath, 'Co-authored-by: blocked <blocked@example.invalid>', $utf8)
Expect-Blocked { & $validator -RepositoryPath $fixture -CommitMessagePath $messagePath } 'a contributor attribution trailer'
& (Join-Path $fixture 'tools/commit_coolstats_release.ps1') -RepositoryPath $fixture -Message 'Initial coolstats fixture' | Out-Null
& $validator -RepositoryPath $fixture -RequireClean | Out-Null
$record = @(Invoke-CgtGit $fixture @('log', '-1', '--format=%an|%ae|%cn|%ce'))[0]
if ($record -cne 'coolstats|coolstats@users.noreply.github.com|coolstats|coolstats@users.noreply.github.com') {
    throw 'Commit wrapper did not pin both author and committer.'
}
$checks++
$tree = @(Invoke-CgtGit $fixture @('write-tree'))[0]
$head = @(Invoke-CgtGit $fixture @('rev-parse', 'HEAD'))[0]
$priorName = [Environment]::GetEnvironmentVariable('GIT_AUTHOR_NAME', 'Process')
$priorEmail = [Environment]::GetEnvironmentVariable('GIT_AUTHOR_EMAIL', 'Process')
try {
    # Deliberately malformed history is confined to this ignored test fixture.
    $env:GIT_AUTHOR_NAME = 'blocked'; $env:GIT_AUTHOR_EMAIL = 'blocked@example.invalid'
    $badObject = @('Fixture identity rejection test' | & git -c ('safe.directory=' + $fixture) -C $fixture commit-tree $tree -p $head)[0]
} finally {
    [Environment]::SetEnvironmentVariable('GIT_AUTHOR_NAME', $priorName, 'Process')
    [Environment]::SetEnvironmentVariable('GIT_AUTHOR_EMAIL', $priorEmail, 'Process')
}
$null = Invoke-CgtGit $fixture @('update-ref', 'refs/heads/identity-test', $badObject)
Expect-Blocked { & $validator -RepositoryPath $fixture } 'an unapproved reachable historical author'
$null = Invoke-CgtGit $fixture @('update-ref', '-d', 'refs/heads/identity-test')
$badTagText = @(('object ' + $head), 'type commit', 'tag identity-test',
    'tagger blocked <blocked@example.invalid> 1700000000 +0000', '', 'Fixture tagger rejection test', '') -join [char]10
$badTag = @($badTagText | & git -c ('safe.directory=' + $fixture) -C $fixture mktag)[0]
if ($LASTEXITCODE -ne 0) { throw 'Could not create the isolated tag audit fixture.' }
$null = Invoke-CgtGit $fixture @('update-ref', 'refs/tags/identity-test', $badTag)
Expect-Blocked { & $validator -RepositoryPath $fixture } 'an unapproved historical tagger'
$null = Invoke-CgtGit $fixture @('update-ref', '-d', 'refs/tags/identity-test')
$null = Invoke-CgtGit $fixture @('update-ref', 'refs/tags/identity-test', $head)
Expect-Blocked { & $validator -RepositoryPath $fixture } 'a lightweight release tag'
$null = Invoke-CgtGit $fixture @('update-ref', '-d', 'refs/tags/identity-test')

# Mock credential retrieval and API responses. Never contact GitHub or read a
# real credential while testing the online rejection paths.
$gitExecutable = (Get-Command git.exe).Source
function git {
    if (($args -contains 'credential') -and ($args -contains 'fill')) {
        $null = @($input)
        $global:LASTEXITCODE = 0
        'username=coolstats'; 'password=fixture-not-a-credential'
    } else { & $gitExecutable @args }
}
$script:auditCase = 'approved'
$script:userChecked = $false
function Invoke-RestMethod {
    param($Uri, $Headers, $ErrorAction)
    if ($Uri -eq 'https://api.github.com/user') {
        $script:userChecked = $true
        return @{ login = $(if ($script:auditCase -eq 'wrong-account') { 'blocked' } else { 'coolstats' }) }
    }
    if (-not $script:userChecked) { throw 'API used before account verification.' }
    if ($Uri -eq 'https://api.github.com/repos/coolstats/cgt') {
        return @{ owner = @{login='coolstats'}; full_name='coolstats/cgt'; fork=$false; default_branch='main'; permissions=@{push=$true} }
    }
    if ($Uri -match '/contributors\?') {
        if ($script:auditCase -eq 'paged-contributor') {
            if ($Uri -like '*page=2') { return @{login='blocked'} }
            Write-Output -NoEnumerate @(1..100 | ForEach-Object { @{login='coolstats'} })
            return
        }
        return @{login='coolstats'}
    }
    if ($Uri -match '/collaborators\?') { return @{login='coolstats'} }
    if ($Uri -match '/commits\?') { Write-Output -NoEnumerate @(); return }
    if ($Uri -match '/releases\?') {
        Write-Output -NoEnumerate @(@{ id=1; author=@{login=$(if ($script:auditCase -eq 'wrong-release') {'blocked'} else {'coolstats'})} })
        return
    }
    if ($Uri -match '/assets\?') {
        return @{ uploader=@{login=$(if ($script:auditCase -eq 'wrong-uploader') {'blocked'} else {'coolstats'})} }
    }
    throw 'Unexpected mocked API endpoint.'
}
Assert-CgtGitHubIdentity $fixture | Out-Null
$checks++
foreach ($case in @('wrong-account', 'paged-contributor', 'wrong-release', 'wrong-uploader')) {
    $script:auditCase = $case; $script:userChecked = $false
    Expect-Blocked { Assert-CgtGitHubIdentity $fixture } $case
}
Write-Output ("PASS release identity guards: $checks checks, isolated fixture, staged privacy/history/author checks, pinned commit identity and paginated API rejection paths.")
