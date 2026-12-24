param(
    [switch]$Reset
)

$ErrorActionPreference = 'Stop'

$target = Join-Path $PSScriptRoot 'jdgenest.ps1'
$profilePath = $PROFILE.CurrentUserCurrentHost
$parent = Split-Path -Parent $profilePath

$startMarker = '# BEGIN jdgenest command'
$endMarker = '# END jdgenest command'

$pattern = '(?ms)^# BEGIN jdgenest command\r?\n.*?^# END jdgenest command[ \t]*(?:\r?\n|$)'
$legacyPattern = '(?m)^# jdgenest command\r?\nfunction global:jdgenest[^\r\n]*(?:\r?\n|$)'

if (!(Test-Path -LiteralPath $target -PathType Leaf)) {
    throw "Script introuvable : $target"
}

New-Item -ItemType Directory -Force -Path $parent | Out-Null

if (!(Test-Path -LiteralPath $profilePath)) {
    New-Item -ItemType File -Path $profilePath | Out-Null
}

$content = [string](Get-Content -LiteralPath $profilePath -Raw)

$exists = ($content -match $pattern) -or
          ($content -match $legacyPattern)

if ($exists) {
    if (!$Reset) {
        throw 'Configuration existante. Utilisez -Reset pour la réinstaller.'
    }

    # Sauvegarde du profil avant modification
    $backup = "$profilePath.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
    Copy-Item -LiteralPath $profilePath -Destination $backup

    # Suppression des anciennes configurations
    $content = [regex]::Replace($content, $pattern, '')
    $content = [regex]::Replace($content, $legacyPattern, '')

    Write-Host 'Ancienne configuration supprimée.' -ForegroundColor Yellow
    Write-Host "Sauvegarde : $backup"
}

$quoted = $target.Replace("'", "''")

$block = @"
$startMarker
function global:jdgenest {
    & '$quoted' @args
}
$endMarker
"@

$content = $content.TrimEnd() + "`r`n`r`n" + $block + "`r`n"

Set-Content -LiteralPath $profilePath -Encoding UTF8 -Value $content -NoNewline

Write-Host "Commande installée dans $profilePath." -ForegroundColor Green
Write-Host 'Ouvrez un nouveau terminal.'