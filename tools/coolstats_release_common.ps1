# Functions only: credentials must never be returned or emitted by this file.
function Invoke-CgtGit {
    param([string]$RepositoryPath, [string[]]$GitArguments)
    $previousPreference = $ErrorActionPreference
    try {
        # Git forwards successful hook output to stderr. Judge success by exit
        # status, while keeping diagnostics and potential private text local.
        $ErrorActionPreference = 'Continue'
        $output = @(& git -c ('safe.directory=' + $RepositoryPath) -c credential.username= -c credential.useHttpPath=false -C $RepositoryPath @GitArguments 2>$null)
        $gitExitCode = $LASTEXITCODE
    }
    catch { throw ('Git step could not run (' + $GitArguments[0] + '); publishing must stop.') }
    finally { $ErrorActionPreference = $previousPreference }
    if ($gitExitCode -ne 0) { throw ('Git step failed (' + $GitArguments[0] + '); publishing must stop.') }
    return $output
}

function Get-CgtRoot {
    param([string]$RepositoryPath)
    $resolved = (Resolve-Path -LiteralPath $RepositoryPath).Path
    if (-not (Test-Path -LiteralPath (Join-Path $resolved '.git'))) {
        throw 'An isolated checkout is required; a parent repository cannot be used.'
    }
    $reported = @(Invoke-CgtGit $resolved @('rev-parse', '--show-toplevel'))
    if ($reported.Count -ne 1 -or [System.IO.Path]::GetFullPath($reported[0]) -ne $resolved) {
        throw 'Release checkout does not match the requested directory.'
    }
    return $resolved
}

function Get-CgtPrivatePattern {
    param([string]$RepositoryPath)
    $safePath = Join-Path $RepositoryPath 'SAFE.md'
    if (-not (Test-Path -LiteralPath $safePath -PathType Leaf)) {
        throw 'Private local SAFE.md instructions are required before release operations.'
    }
    $rules = [System.IO.File]::ReadAllText($safePath)
    $patternLine = [regex]::Match($rules, '(?m)^PrivateIdentityPatterns:\s*(.+)\r?$')
    if (-not $patternLine.Success) { throw 'Private identity checks have not been configured.' }
    $pattern = $patternLine.Groups[1].Value.Trim()
    try { $null = [regex]::new($pattern) } catch { throw 'Invalid private identity check configuration.' }
    return $pattern
}

function Assert-CgtPublicText {
    param([string]$Text, [string]$PrivatePattern)
    if ([regex]::IsMatch($Text, $PrivatePattern)) {
        throw 'Private identity text detected. Do not publish; repair content/history first.'
    }
    # This project has no additional coauthors or contributor attribution trailers.
    if ($Text -match '(?im)^(Co-authored-by|Signed-off-by|Co-developed-by|Reviewed-by):') {
        throw 'Contributor attribution trailer detected. Do not publish.'
    }
}

function Assert-CgtAssetPrivacy {
    param([string]$RepositoryPath, [string]$AssetPath)
    $privatePattern = Get-CgtPrivatePattern $RepositoryPath
    if ([System.IO.Path]::GetExtension($AssetPath) -ieq '.zip') {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [System.IO.Compression.ZipFile]::OpenRead($AssetPath)
        try {
            foreach ($entry in $archive.Entries) {
                if ($entry.FullName -ceq 'ForeverRaidTeams/VioletGemHD.tga') {
                    # Permit only the reviewed, metadata-free 128x128 BGRA texture.
                    $sha = [System.Security.Cryptography.SHA256]::Create()
                    $stream = $entry.Open()
                    try { $digest = [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') }
                    finally { $stream.Dispose(); $sha.Dispose() }
                    if ($digest -cne '6CA68D6CB4A7A4E5762438BE26D602F956F48DD99F2EAD15109DFA1A7965BBC9') {
                        throw 'Unreviewed roster texture. Publishing must stop.'
                    }
                    continue
                }
                if ($entry.FullName -cne 'ForeverRaidTeams/LICENSE' -and $entry.FullName -notmatch '^ForeverRaidTeams/[A-Za-z0-9_]+\.(lua|toc)$') {
                    throw 'Unexpected release asset contents; publishing must stop.'
                }
                $reader = New-Object System.IO.StreamReader($entry.Open())
                try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
                Assert-CgtPublicText $text $privatePattern
                if ($entry.FullName.EndsWith('.toc') -and $text -notmatch '(?m)^## Author: coolstats\r?$') {
                    throw 'Release addon author is not the approved identity.'
                }
            }
        } finally { $archive.Dispose() }
    } else {
        Assert-CgtPublicText ([System.IO.File]::ReadAllText($AssetPath)) $privatePattern
    }
}

function Assert-CgtGitHubIdentity {
    param([string]$RepositoryPath)
    $credentialLines = $null
    $credentialFields = @{}
    $headers = $null
    $oldPrompt = [Environment]::GetEnvironmentVariable('GIT_TERMINAL_PROMPT', 'Process')
    try {
        $env:GIT_TERMINAL_PROMPT = '0'
        # The existing GCM credential is stored for github.com. Query with the
        # exact repository URL, without inventing a different credential key.
        # The live /user response, rather than a credential label, pins identity.
        $request = 'url=https://github.com/coolstats/cgt.git' + [char]10 + [char]10
        try {
            $credentialPreference = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            $credentialLines = $request | & git -c ('safe.directory=' + $RepositoryPath) -C $RepositoryPath -c credential.username= -c credential.useHttpPath=false -c credential.interactive=false credential fill 2>$null
            $credentialExitCode = $LASTEXITCODE
        } catch { throw 'Approved GitHub credential is unavailable. Publishing must stop.' }
        finally { $ErrorActionPreference = $credentialPreference }
        if ($credentialExitCode -ne 0) { throw 'Approved GitHub credential is unavailable. Publishing must stop.' }
        foreach ($line in $credentialLines) {
            $parts = $line -split '=', 2
            if ($parts.Count -eq 2) { $credentialFields[$parts[0]] = $parts[1] }
        }
        if (-not $credentialFields.password) { throw 'No GitHub credential was returned.' }
        $headers = @{
            Authorization = 'Bearer ' + $credentialFields.password
            Accept = 'application/vnd.github+json'
            'X-GitHub-Api-Version' = '2022-11-28'
            'User-Agent' = 'coolstats-release-guard'
        }
        function Read-CgtApi {
            param([string]$ApiPath, [switch]$AllowEmpty)
            try {
                # Windows PowerShell REST responses can arrive as one pipeline
                # object containing an entire JSON array, including empty arrays.
                # Enumerate explicitly so page sizes and empty lists are correct.
                $response = Invoke-RestMethod -Uri ('https://api.github.com' + $ApiPath) -Headers $headers -ErrorAction Stop
                foreach ($responseItem in $response) { Write-Output $responseItem }
            }
            catch {
                if ($AllowEmpty -and $_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 409) { return }
                throw 'GitHub identity/provenance audit could not complete. Publishing must stop.'
            }
        }
        function Read-CgtPages {
            param([string]$ApiPath, [switch]$AllowEmpty)
            for ($page = 1; ; $page++) {
                $items = @(Read-CgtApi ($ApiPath + '?per_page=100&page=' + $page) -AllowEmpty:$AllowEmpty |
                    Where-Object { $null -ne $_ })
                foreach ($item in $items) { Write-Output $item }
                if ($items.Count -lt 100) { break }
            }
        }
        $account = Read-CgtApi '/user'
        if ($account.login -cne 'coolstats') { throw 'Authenticated GitHub account is not coolstats. Publishing must stop.' }
        $repository = Read-CgtApi '/repos/coolstats/cgt'
        if ($repository.owner.login -cne 'coolstats' -or $repository.full_name -cne 'coolstats/cgt' -or
            $repository.fork -or $repository.default_branch -cne 'main' -or -not $repository.permissions.push) {
            throw 'Unexpected GitHub repository owner, provenance, branch or publishing permission.'
        }
        foreach ($person in @(Read-CgtPages '/repos/coolstats/cgt/contributors' -AllowEmpty)) {
            if ($person.login -cne 'coolstats') { throw 'Unapproved public contributor found. Publishing must stop.' }
        }
        foreach ($person in @(Read-CgtPages '/repos/coolstats/cgt/collaborators')) {
            if ($person.login -cne 'coolstats') { throw 'Unapproved repository collaborator found. Publishing must stop.' }
        }
        foreach ($commit in @(Read-CgtPages '/repos/coolstats/cgt/commits' -AllowEmpty)) {
            if ($commit.author.login -cne 'coolstats' -or $commit.committer.login -cne 'coolstats' -or
                $commit.commit.author.name -cne 'coolstats' -or $commit.commit.committer.name -cne 'coolstats' -or
                $commit.commit.author.email -cne 'coolstats@users.noreply.github.com' -or
                $commit.commit.committer.email -cne 'coolstats@users.noreply.github.com') {
                throw 'Unapproved public commit identity found. Publishing must stop.'
            }
        }
        foreach ($release in @(Read-CgtPages '/repos/coolstats/cgt/releases')) {
            if ($release.author.login -cne 'coolstats') { throw 'Unapproved release author found. Publishing must stop.' }
            foreach ($asset in @(Read-CgtPages ('/repos/coolstats/cgt/releases/' + $release.id + '/assets'))) {
                if ($asset.uploader.login -cne 'coolstats') { throw 'Unapproved release asset uploader found. Publishing must stop.' }
            }
        }
        Write-Output 'PASS: live GitHub account, repository, contributors, collaborators, commits and release identities are coolstats-only.'
    } finally {
        $credentialLines = $null
        $credentialFields.Clear()
        if ($headers) { $headers.Clear() }
        $account = $null; $repository = $null
        [Environment]::SetEnvironmentVariable('GIT_TERMINAL_PROMPT', $oldPrompt, 'Process')
    }
}
