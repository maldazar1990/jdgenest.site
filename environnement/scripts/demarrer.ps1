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
    $secretMode = & "$PSScriptRoot/secret-mode.ps1"
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') {
        $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml")
    }
    docker @compose config --quiet
    if ($LASTEXITCODE) { throw 'Invalid configuration.' }
    if ($Build) {
        docker @compose build site web
        if ($LASTEXITCODE) { throw 'Construction impossible.' }
    }
    docker @compose up -d --no-build --wait --wait-timeout 90
    if ($LASTEXITCODE) { throw 'Check local service health.' }
    Write-Output 'http://127.0.0.1:8000/'
} finally {
    Pop-Location
}
