$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
& (Join-Path $PSScriptRoot 'scripts/construire.ps1') @args
if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }
