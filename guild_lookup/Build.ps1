[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
# Compatibility entry point: only the unified addon is packaged.
& (Join-Path $PSScriptRoot '..\raid_teams\Build.ps1')
