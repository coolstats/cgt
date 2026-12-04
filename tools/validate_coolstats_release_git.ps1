[CmdletBinding()]
param(
    [string]$RepositoryPath,
    [switch]$CheckRemote,
    [switch]$RequireClean,
    [switch]$RequireStaged,
    [string]$CommitMessagePath
)
$ErrorActionPreference = 'Stop'
if (-not $RepositoryPath) { $RepositoryPath = Split-Path $PSScriptRoot -Parent }
. (Join-Path $PSScriptRoot 'coolstats_release_common.ps1')
$root = Get-CgtRoot $RepositoryPath
$privatePattern = Get-CgtPrivatePattern $root
$expectedUrl = 'https://github.com/coolstats/cgt.git'
$remotes = @(Invoke-CgtGit $root @('remote'))
if ($remotes.Count -ne 1 -or $remotes[0] -cne 'origin') { throw 'Exactly one approved origin remote is required.' }
foreach ($argsList in @(
    @('remote', 'get-url', '--all', 'origin'),
    @('remote', 'get-url', '--push', '--all', 'origin'),
    @('config', '--get-all', 'remote.origin.url')
)) {
    $urls = @(Invoke-CgtGit $root $argsList)
    if ($urls.Count -ne 1 -or $urls[0] -cne $expectedUrl) { throw 'Unapproved origin URL or URL rewrite detected.' }
}
foreach ($pair in @(
    @('user.name', 'coolstats'),
    @('user.email', 'coolstats@users.noreply.github.com'),
    @('core.hooksPath', 'tools/git-hooks')
)) {
    $value = @(Invoke-CgtGit $root @('config', '--local', '--get', $pair[0]))
    if ($value.Count -ne 1 -or $value[0] -cne $pair[1]) { throw 'Repository-local release identity or hooks configuration is not pinned.' }
}
foreach ($kind in @('GIT_AUTHOR_IDENT', 'GIT_COMMITTER_IDENT')) {
    $identity = @(Invoke-CgtGit $root @('var', $kind))
    if ($identity.Count -ne 1 -or $identity[0] -cnotmatch '^coolstats <coolstats@users\.noreply\.github\.com> [0-9]+ [+-][0-9]{4}$') {
        throw 'Effective author/committer identity is not coolstats.'
    }
}
$branch = @(Invoke-CgtGit $root @('symbolic-ref', '--short', 'HEAD'))
if ($branch.Count -ne 1 -or $branch[0] -cne 'main') { throw 'Releases must use the main branch.' }
foreach ($privatePath in @('SAFE.md', 'AGENTS.md')) {
    $null = Invoke-CgtGit $root @('check-ignore', '--quiet', '--', $privatePath)
}
if (@(Invoke-CgtGit $root @('ls-files', '--unmerged')).Count -ne 0) { throw 'Unmerged index entries cannot be published.' }
$paths = @(Invoke-CgtGit $root @('ls-files', '--cached'))
foreach ($path in $paths) {
    if ($path -match '(^|/)(SAFE\.md|AGENTS\.md)$|^(\.reference|\.backups|\.tools|\.local|dist)/|(^|/)(WTF|SavedVariables)/|^.*\.png$') {
        throw 'Private instructions, local artifacts or unreviewed media are staged/tracked. Publishing must stop.'
    }
    Assert-CgtPublicText $path $privatePattern
    $text = (Invoke-CgtGit $root @('show', (':' + $path))) -join [char]10
    Assert-CgtPublicText $text $privatePattern
}
if ($paths -contains 'raid_teams/ForeverRaidTeams/ForeverRaidTeams.toc') {
    $toc = (Invoke-CgtGit $root @('show', ':raid_teams/ForeverRaidTeams/ForeverRaidTeams.toc')) -join [char]10
    if ($toc -notmatch '(?m)^## Author: coolstats$') { throw 'Public addon author must be coolstats.' }
}
$refs = @(Invoke-CgtGit $root @('for-each-ref', '--format=%(refname)'))
if ($refs.Count -gt 0) {
    foreach ($record in @(Invoke-CgtGit $root @('log', '--all', '--format=%an%x09%ae%x09%cn%x09%ce'))) {
        $fields = $record -split [char]9
        if ($fields.Count -ne 4 -or $fields[0] -cne 'coolstats' -or $fields[2] -cne 'coolstats' -or
            $fields[1] -cne 'coolstats@users.noreply.github.com' -or $fields[3] -cne 'coolstats@users.noreply.github.com') {
            throw 'Reachable history contains an unapproved author or committer. Publishing must stop.'
        }
    }
    $messages = (Invoke-CgtGit $root @('log', '--all', '--format=%B')) -join [char]10
    Assert-CgtPublicText $messages $privatePattern
    foreach ($objectLine in @(Invoke-CgtGit $root @('rev-list', '--objects', '--all'))) {
        $objectFields = $objectLine -split ' ', 2
        $objectType = @(Invoke-CgtGit $root @('cat-file', '-t', $objectFields[0]))[0]
        if ($objectType -eq 'blob' -or $objectType -eq 'tag') {
            if ($objectFields.Count -gt 1) {
                Assert-CgtPublicText $objectFields[1] $privatePattern
                if ($objectFields[1] -match '(^|/)(SAFE\.md|AGENTS\.md)$|^(\.reference|\.backups|\.tools|\.local|dist)/') {
                    throw 'Private files exist in reachable history. Publishing must stop.'
                }
            }
            $historicalText = (Invoke-CgtGit $root @('cat-file', '-p', $objectFields[0])) -join [char]10
            Assert-CgtPublicText $historicalText $privatePattern
        }
    }
    foreach ($tag in @(Invoke-CgtGit $root @('for-each-ref', '--format=%(objecttype)%09%(taggername)%09%(taggeremail)', 'refs/tags'))) {
        $fields = $tag -split [char]9
        if ($fields[0] -cne 'tag' -or $fields[1] -cne 'coolstats' -or $fields[2] -cne '<coolstats@users.noreply.github.com>') {
            throw 'Unapproved tag identity or unannotated tag found. Publishing must stop.'
        }
    }
}
if ($CommitMessagePath) {
    $resolvedMessagePath = (Resolve-Path -LiteralPath $CommitMessagePath).Path
    Assert-CgtPublicText ([System.IO.File]::ReadAllText($resolvedMessagePath)) $privatePattern
}
if ($RequireStaged -and @(Invoke-CgtGit $root @('diff', '--cached', '--name-only')).Count -eq 0) { throw 'No changes are staged.' }
if ($RequireClean -and @(Invoke-CgtGit $root @('status', '--porcelain', '--untracked-files=normal')).Count -ne 0) {
    throw 'Release checkout must be clean.'
}
if ($CheckRemote) { Assert-CgtGitHubIdentity $root }
Write-Output 'PASS: isolated checkout, origin, private exclusions, public content and reachable identities are coolstats-only.'
