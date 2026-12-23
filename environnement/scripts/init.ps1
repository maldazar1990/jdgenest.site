param([string]$Config, [switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$isLocal = [string]::IsNullOrWhiteSpace($Config)
if ($isLocal) { $target = Join-Path $root '.env' }
else { $target = (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path }
if (-not $isLocal) {
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { throw 'Fichier de configuration introuvable.' }
} elseif (Test-Path -LiteralPath $target) {
    Write-Output '.env existe déjà : conservé.'
} else {
    $source = Join-Path $root '.env.example'
    $inputStream = [IO.File]::OpenRead($source)
    try {
        $outputStream = [IO.File]::Open($target, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
    } finally { $inputStream.Dispose() }
    Write-Output '.env créé depuis .env.example : adapter les paramètres.'
}
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Write-Error 'Docker est indisponible.'; exit 1 }
& docker compose version *> $null
if ($LASTEXITCODE -ne 0) { Write-Error 'Docker Compose est indisponible.'; exit 1 }
& docker info --format '{{.OSType}}' *> $null
if ($LASTEXITCODE -ne 0) { Write-Error 'Le moteur Docker est inaccessible.'; exit 1 }
if ($isLocal) {
    $compose = @('compose','--project-directory',$root,'--env-file',(Join-Path $root 'environnement/config/dev.defaults'),'--env-file',$target,'-p','jdgenest-dev','-f',(Join-Path $root 'docker-compose.yml'),'-f',(Join-Path $root 'environnement/dev.yml'))
} else {
    $compose = @('compose','--project-directory',$root,'--env-file',$target,'-f',(Join-Path $root 'docker-compose.yml'))
}
if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',(Join-Path $root 'environnement/config/mail-secret.yml')) }
try {
    $raw = & docker @compose config --format json
    if ($LASTEXITCODE -ne 0) { throw 'Configuration Compose invalide.' }
    $resolvedCompose = $raw | ConvertFrom-Json
} catch { Write-Error 'Configuration Compose invalide.'; exit 1 }
$missing = $false
$required = @('db_password','db_root','redis_password')
if (-not $isLocal) { $required += 'app_key' }
if ($env:JDGENEST_MAIL_SECRET -eq '1') { $required += 'mail_password' }
$directory = Split-Path -Parent $resolvedCompose.secrets.db_password.file
foreach ($name in $required) {
    $path = $resolvedCompose.secrets.$name.file
    if (-not $path -or [IO.Path]::GetFullPath($path) -ne [IO.Path]::GetFullPath((Join-Path $directory $name))) { throw "Unexpected secret path: $name" }
    if (-not (Test-Path -LiteralPath $path)) {
        if ($CheckOnly) { Write-Warning "Secret absent : $name" }
        $missing = $true
    } elseif (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -eq 0) {
        throw "Secret invalide : $name"
    }
}
if ($isLocal) {
    $dpapi = Join-Path $env:LOCALAPPDATA 'JDGenestLocal/docker-dev/app_key.dpapi'
    if (-not (Test-Path -LiteralPath $dpapi -PathType Leaf) -or (Get-Item -LiteralPath $dpapi).Length -eq 0) { throw 'Clé Windows protégée absente ou vide.' }
}
if ($missing) {
    if ($CheckOnly) { exit 1 }
    $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
    if (-not (Test-Path -LiteralPath $bash)) { throw 'Git Bash requis pour importer les secrets.' }
    & $bash "$PSScriptRoot/prepare-secrets.sh".Replace('\','/') $target.Replace('\','/') $directory.Replace('\','/') @required
    if ($LASTEXITCODE) { exit 1 }
}
Write-Output 'Docker, configuration Compose et fichiers de secrets vérifiés. Vérifier séparément le schéma de base de données.'
exit 0
