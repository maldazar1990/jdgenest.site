param(
    [Parameter(Position=0)]
    [ValidateSet('help','config','doctor','apply','build','install','start','update','rollback','stop','restart','status','logs','worker','scheduler','stop-worker','stop-scheduler')]
    [string]$Action = 'help',
    [Parameter(Position=1)]
    [string]$Config,
    [ValidateSet('default','check','full','assets','composer','confirm-compatible')]
    [string]$Mode = 'default'
)
$ErrorActionPreference = 'Stop'
if ($Config -like '--*') {
    $requested = $Config.Substring(2)
    if ($Mode -ne 'default' -or $requested -notin @('check','full','assets','composer','confirm-compatible')) { throw 'Option invalide.' }
    $Mode = $requested
    $Config = $null
}
$params = @{ Action = $Action; Mode = $Mode }
if (-not [string]::IsNullOrWhiteSpace($Config)) { $params.Config = $Config }
& (Join-Path $PSScriptRoot 'site.ps1') @params
exit $LASTEXITCODE
