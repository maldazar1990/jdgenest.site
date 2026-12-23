$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
& (Join-Path $PSScriptRoot 'scripts/aide.ps1') @args
if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }
