param()
$ErrorActionPreference = 'Stop'
$target = Join-Path $PSScriptRoot 'jdgenest.ps1'
$profilePath = $PROFILE.CurrentUserCurrentHost
$parent = Split-Path -Parent $profilePath
New-Item -ItemType Directory -Force -Path $parent | Out-Null
if (!(Test-Path -LiteralPath $profilePath)) { New-Item -ItemType File -Path $profilePath | Out-Null }
$marker = '# jdgenest command'
$content = Get-Content -LiteralPath $profilePath -Raw
if ($content -like "*$marker*") { throw 'Une configuration jdgenest existe déjà dans le profil ; vérifier manuellement.' }
$quoted = $target.Replace("'", "''")
Add-Content -LiteralPath $profilePath -Encoding UTF8 -Value "`n$marker`nfunction global:jdgenest { & '$quoted' @args }"
Write-Host "Commande installée dans $profilePath. Ouvrez un nouveau terminal."
