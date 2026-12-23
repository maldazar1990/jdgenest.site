$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
& (Join-Path $PSScriptRoot 'scripts/init.ps1') @args
if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }
