param([string]$Settings = '.env')
$mode = 'file'
if (Test-Path -LiteralPath $Settings) {
    $matchesMode = @(Get-Content -LiteralPath $Settings | Where-Object { $_ -match '^\s*SECRET_MODE\s*=' })
    if ($matchesMode.Count -gt 1) { throw 'SECRET_MODE duplique.' }
    if ($matchesMode.Count -eq 1) { $mode = (($matchesMode[0] -split '=',2)[1] -split '#',2)[0].Trim().Trim([char]34,[char]39) }
}
if ($mode -cnotin @('env','file')) { throw 'SECRET_MODE invalide.' }
$mode
