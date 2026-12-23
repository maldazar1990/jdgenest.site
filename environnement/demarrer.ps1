$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
& (Join-Path $PSScriptRoot 'scripts/demarrer.ps1') @args
if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }
