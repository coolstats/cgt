[CmdletBinding(SupportsShouldProcess)]
param([string]$AddOnsPath = 'D:\World of Warcraft\_forever_\Interface\AddOns')
$ErrorActionPreference = 'Stop'
# Compatibility entry point: this cannot reinstall the separate GuildLookup addon.
& (Join-Path $PSScriptRoot '..\raid_teams\Install.ps1') @PSBoundParameters
