param([string]$Config, [switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
if (-not (Test-Path -LiteralPath $bash -PathType Leaf)) { throw 'Git Bash requis.' }
$script = (Join-Path $PSScriptRoot 'init.sh').Replace('\','/')
$arguments = @()
if ([string]::IsNullOrWhiteSpace($Config)) { $arguments += '--windows' }
if ($CheckOnly) { $arguments += '--check-only' }
if (-not [string]::IsNullOrWhiteSpace($Config)) {
    $arguments += (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path.Replace('\','/')
}
& $bash $script @arguments
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
exit 0
