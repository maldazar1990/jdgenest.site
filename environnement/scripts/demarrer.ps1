param([switch]$Build)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
try {
    if ((docker context show) -ne 'desktop-linux' -or $env:DOCKER_HOST) {
        throw 'Local Docker Desktop required.'
    }
    $compose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults')
    if (Test-Path -LiteralPath '.env') { $compose += @('--env-file','.env') }
    $compose += @('-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml')
    if ($env:JDGENEST_MAIL_SECRET -eq '1') {
        if (-not $env:SECRET_DIR) { $env:SECRET_DIR = Join-Path $env:LOCALAPPDATA 'JDGenestLocal\docker-dev' }
        $compose += @('-f','environnement/config/mail-secret.yml')
    }
    $private = Join-Path $env:LOCALAPPDATA 'JDGenestLocal\docker-dev'
    $file = Join-Path $private 'app_key.dpapi'
    if (!(Test-Path -LiteralPath $file)) { throw 'Local protected key missing.' }
    docker @compose config --quiet
    if ($LASTEXITCODE) { throw 'Invalid configuration.' }
    if ($Build) {
        docker @compose build site web
        if ($LASTEXITCODE) { throw 'Construction impossible.' }
    }
    docker @compose up -d --no-build site
    if ($LASTEXITCODE) { throw 'PHP service unavailable.' }
    $id = docker @compose ps -q site
    if (!$id -or (docker inspect --format '{{.Name}}' $id) -ne '/jdgenest-dev-site-1') {
        throw 'Unexpected local project.'
    }
    $secret = ConvertTo-SecureString ([IO.File]::ReadAllText($file))
    try {
        $OutputEncoding = [Text.UTF8Encoding]::new($false)
        ([pscredential]::new('local',$secret)).GetNetworkCredential().Password |
            docker exec -i $id php /usr/local/bin/receive-key.php
        if ($LASTEXITCODE) { throw 'Cannot initialize PHP key.' }
    } finally {
        $secret.Dispose()
    }
    docker @compose up -d --no-build --wait --wait-timeout 90
    if ($LASTEXITCODE) { throw 'Check local service health.' }
    Write-Output 'http://127.0.0.1:8000/'
} finally {
    Pop-Location
}
