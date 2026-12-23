$helpFile = Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/aide.txt'
Get-Content -LiteralPath $helpFile -Encoding UTF8
