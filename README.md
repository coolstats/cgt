# Cool Guild Tools

Guild search, shared roles and professions, and four synchronized 20-player raid
teams for WoW Forever (Interface 16001). Maintained by **coolstats**.

| Addon | Purpose |
| --- | --- |
| [Cool Guild Tools](raid_teams/README.md) | Guild search, role/profession columns, four raid rosters and a shared Professions tab. |

Build with `.\raid_teams\Build.ps1` and install with `.\raid_teams\Install.ps1`.
Prepare an upload with `.\raid_teams\Release.ps1`: it verifies the ZIP against
the runtime source and writes release notes, metadata and SHA-256 checksums in
`dist/`. Update `raid_teams/CHANGELOG.txt` alongside each release version.
The installable folder remains `ForeverRaidTeams` and its saved database retains
the same name, preserving existing raid, role and profession data. The installer
backs up the old separate `GuildLookup` directory to `.backups/` before retiring
it. Restart the client after updating. Only **Cool Guild Tools** loads.

`guild_lookup/` retains search documentation/tests and forwarding build/install
commands; all runtime modules now live in `raid_teams/ForeverRaidTeams/`.

## Release ownership

Release authors, committers, taggers and uploaders must use **coolstats** only.
The repository includes guarded local release tools; there is no automated bot
publisher or app/PR release workflow.

Run the identity validator before every release commit, tag or push:

    .\tools\validate_coolstats_release_git.ps1

After reviewing and staging the intended files, use the guarded commit script:

    .\tools\commit_coolstats_release.ps1 -Message "Release Cool Guild Tools 0.9.12"

The manual publishing sequence uses the guarded push script for main, then the
guarded annotated tag and tag push:

    .\tools\push_coolstats_release.ps1
    .\tools\tag_coolstats_release.ps1 -TagName v0.9.12
    .\tools\push_coolstats_release.ps1 -TagName v0.9.12

Network release checks use the repository owner's Windows Git Credential
Manager credential and verify the live GitHub account before publishing.
Run those checks in the approved local shell. A local private SAFE.md policy is
required and must stay ignored. GitHub Releases and their assets are published
manually through the verified owner account after the Git checks pass.

Test rejection paths with:

    .\tools\tests\release_guards.ps1

## License

MIT. See [LICENSE](LICENSE).
