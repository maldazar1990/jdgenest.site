param(
    [string]$Config,
    [AllowEmptyCollection()][AllowEmptyString()][string[]]$ArtisanArguments = @()
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$local = [string]::IsNullOrWhiteSpace($Config)
$settings = if ($local) { Join-Path $root '.env' } else { (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path }
$profileSettings = if (Test-Path -LiteralPath $settings -PathType Leaf) { $settings } elseif ($local) { Join-Path $root 'environnement/config/dev.defaults' } else { throw 'Fichier de configuration introuvable.' }

# Inspect only the profile aliases, without evaluating or printing the env file.
$values = @{}
foreach ($line in Get-Content -LiteralPath $profileSettings -Encoding UTF8) {
    if ($line -match '^\s*(SITE_ENV|APP_ENV)\s*=\s*([^#]*)') {
        $values[$Matches[1]] = $Matches[2].Trim().Trim([char]34,[char]39).ToLowerInvariant()
    }
}
$profiles = @()
foreach ($key in 'SITE_ENV','APP_ENV') {
    if (-not $values[$key]) { continue }
    switch ($values[$key]) {
        { $_ -in 'local','dev','development' } { $profiles += 'dev' }
        { $_ -in 'prod','production' } { $profiles += 'prod' }
        default { throw "Environnement invalide : $key" }
    }
}
if ($profiles.Count -eq 0) { throw 'SITE_ENV ou APP_ENV requis.' }
if ($profiles -contains 'dev' -and $profiles -contains 'prod') { throw 'SITE_ENV et APP_ENV contradictoires.' }
$profile = if ($profiles -contains 'prod') { 'prod' } else { 'dev' }
if ($local -and $profile -ne 'dev') { throw 'Le lanceur Windows local est réservé au développement ; indiquer une configuration explicite.' }

$saved = @{}
foreach ($key in 'SITE_ENV','APP_ENV','JDGENEST_ENV') { $saved[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
Push-Location $root
try {
    $env:SITE_ENV = if ($profile -eq 'prod') { 'production' } else { 'local' }
    $env:APP_ENV = $env:SITE_ENV
    $env:JDGENEST_ENV = $profile
    $compose = @('compose','--project-directory',$root)
    if ($local) {
        $compose += @('--env-file',(Join-Path $root 'environnement/config/dev.defaults'))
        if (Test-Path -LiteralPath $settings -PathType Leaf) { $compose += @('--env-file',$settings) }
        $compose += @('-p','jdgenest-dev','-f',(Join-Path $root 'docker-compose.yml'),'-f',(Join-Path $root 'environnement/dev.yml'))
    } else {
        $compose += @('--env-file',$settings,'-f',(Join-Path $root 'docker-compose.yml'),'-f',(Join-Path $root "environnement/$profile.yml"))
    }
    if ($env:JDGENEST_DEV_VENDOR -eq '1') {
        if ($profile -ne 'dev') { throw 'JDGENEST_DEV_VENDOR est réservé au développement.' }
        $compose += @('-f',(Join-Path $root 'environnement/dev-vendor.yml'))
    }
    $secretMode = & "$PSScriptRoot/secret-mode.ps1" $settings
    $compose += @('-f',(Join-Path $root "environnement/secrets-$secretMode.yml"))
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',(Join-Path $root "environnement/config/mail-secret-$secretMode.yml")) }
    $hashLine = @(docker @compose config --hash site)
    if ($LASTEXITCODE -ne 0 -or $hashLine.Count -ne 1 -or $hashLine[0] -notmatch '^site\s+([a-f0-9]{64})$') { throw 'Empreinte Compose du site illisible.' }
    $expectedHash = $Matches[1]
    $containers = @(docker @compose ps -q site)
    if ($LASTEXITCODE -ne 0 -or $containers.Count -ne 1 -or $containers[0] -notmatch '^[a-f0-9]{12,64}$') { throw 'Un conteneur site actif unique est requis.' }
    $labelsJson = docker inspect --format '{{json .Config.Labels}}' $containers[0]
    if ($LASTEXITCODE -ne 0) { throw 'Étiquettes du site actif illisibles.' }
    $labels = $labelsJson | ConvertFrom-Json
    if ($labels.'com.docker.compose.config-hash' -cne $expectedHash) { throw 'La configuration du site actif diffère du fichier sélectionné. Vérifier la cible et appliquer la configuration avant Artisan.' }
    if ($env:JDGENEST_DEV_VENDOR -eq '1') {
        $expectedLock = (Get-FileHash -LiteralPath (Join-Path $root 'code/composer.lock') -Algorithm SHA256).Hash.ToLowerInvariant()
        $actualLock = docker @compose exec -T site sh -c 'test -r /srv/site/vendor/autoload.php && cat /srv/site/vendor/.jdgenest-lock.sha256'
        if ($LASTEXITCODE -ne 0 -or "$actualLock".Trim() -cne $expectedLock) { throw 'Vendor et composer.lock divergent : utiliser composer install.' }
    }
    $compose += 'exec'
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { $compose += '-T' }
    $compose += @('--user','www-data','--workdir','/srv/site','site','sh','/usr/local/bin/site-start','php','-r')

    # Windows PowerShell 5.1 cannot reliably pass empty strings or embedded
    # quotes to native executables. Encode the argument vector, not the data
    # streams, and replace PHP with Artisan so signals and exit status survive.
    $php = @'
$a=json_decode(base64_decode($argv[2],true),true,512,JSON_THROW_ON_ERROR);if(!is_array($a)||!function_exists('pcntl_exec')){fwrite(STDERR,"Cannot forward Artisan arguments.\n");exit(127);}array_unshift($a,'/srv/site/artisan');pcntl_exec(PHP_BINARY,$a);fwrite(STDERR,"Cannot execute Artisan.\n");exit(127);
'@
    $code = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($php))
    $json = ConvertTo-Json -InputObject @($ArtisanArguments) -Compress -Depth 4
    $payload = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
    & docker @compose 'eval(base64_decode($argv[1]));' $code $payload
    exit $LASTEXITCODE
} finally {
    foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key], 'Process') }
    Pop-Location
}
