param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Arguments)
if ($Arguments.Count -gt 0 -and $Arguments[0] -eq 'init') {
    if ($Arguments.Count -ne 1) { Write-Error 'Usage : jdgenest init'; exit 64 }
    & (Join-Path $PSScriptRoot 'environnement/init.ps1')
    exit $LASTEXITCODE
}
& (Join-Path $PSScriptRoot 'environnement/site.ps1') @Arguments
exit $LASTEXITCODE
