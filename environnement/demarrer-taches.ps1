$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
& (Join-Path $PSScriptRoot 'scripts/demarrer-taches.ps1') @args
if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }
