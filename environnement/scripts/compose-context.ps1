# Fonctions communes de sélection du profil et de construction des arguments Compose.
function Get-SiteProfile([string]$Config, [string]$Root, [string]$Action) {
    $resolvedConfig = if ([string]::IsNullOrWhiteSpace($Config)) { $null } else { (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path }
    $isLocal = [string]::IsNullOrWhiteSpace($Config)
    $envFile = if ($resolvedConfig) { $resolvedConfig } else { Join-Path $Root '.env' }
    $values = @{}
    if (Test-Path -LiteralPath $envFile -PathType Leaf) {
        foreach ($line in Get-Content -LiteralPath $envFile -Encoding UTF8) {
            if ($line -match '^\s*(SITE_ENV|APP_ENV)\s*=\s*([^#]*)') {
                $values[$Matches[1]] = $Matches[2].Trim().Trim([char]34,[char]39).ToLowerInvariant()
            }
        }
    }
    $profiles = @()
    foreach ($key in 'SITE_ENV','APP_ENV') {
        if (-not $values[$key]) { continue }
        switch ($values[$key]) {
            { $_ -in 'local','dev','development' } { $profiles += 'dev' }
            { $_ -in 'prod','production' } { $profiles += 'prod' }
            default { throw "Invalid environment: $key" }
        }
    }
    if ($profiles -contains 'dev' -and $profiles -contains 'prod') { throw 'SITE_ENV and APP_ENV conflict.' }
    if ($Action -ne 'help' -and $profiles.Count -eq 0 -and (Test-Path -LiteralPath $envFile)) { throw 'SITE_ENV or APP_ENV required.' }
    [pscustomobject]@{ ResolvedConfig = $resolvedConfig; IsLocal = $isLocal; EnvFile = $envFile; Profile = $(if ($profiles -contains 'prod') { 'prod' } else { 'dev' }); Profiles = $profiles }
}

function Get-SiteComposeArgs([string]$Root, [bool]$IsLocal, [string]$ResolvedConfig, [string]$Profile) {
    if ($IsLocal) {
        $compose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults')
        if (Test-Path -LiteralPath (Join-Path $Root '.env')) { $compose += @('--env-file','.env') }
        $compose += @('-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml','-f','environnement/async.yml','-f','environnement/async-dev.yml')
    } else {
        $compose = @('compose','--project-directory','.','--env-file',$ResolvedConfig,
            '-f','docker-compose.yml','-f',"environnement/$Profile.yml",'-f','environnement/async.yml')
        if ($Profile -eq 'dev') { $compose += @('-f','environnement/async-dev.yml') }
    }
    if ($env:JDGENEST_DEV_VENDOR -eq '1') {
        if (-not $IsLocal -or $Profile -ne 'dev') { throw 'JDGENEST_DEV_VENDOR est réservé au développement local.' }
        $compose += @('-f','environnement/dev-vendor.yml')
    }
    $secretSettings = if ($ResolvedConfig) { $ResolvedConfig } else { Join-Path $Root '.env' }
    $secretMode = & (Join-Path $Root 'environnement/scripts/secret-mode.ps1') $secretSettings
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml",'-f','environnement/config/mail-secret-async.yml') }
    $compose
}

