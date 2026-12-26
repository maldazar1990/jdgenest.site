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
    if ($env:JDGENEST_DEV_VENDOR -eq '1') { $compose += @('-f','environnement/dev-vendor.yml','-f','environnement/async.yml','-f','environnement/async-dev.yml') }
    $secretMode = & "$PSScriptRoot/secret-mode.ps1"
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') {
        $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml")
    }
    docker @compose config --quiet
    if ($LASTEXITCODE) { throw 'Invalid configuration.' }
    if ($Build) { throw 'La compilation locale est désactivée ; utiliser les images publiées sur GHCR.' }
    if ($env:JDGENEST_DEV_VENDOR -eq '1') {
        docker @compose --profile tools run --rm --no-deps --pull never -T --entrypoint sh composer -ec 'test -f vendor/autoload.php && test -f vendor/.jdgenest-lock.sha256 && test "$(cat vendor/.jdgenest-lock.sha256)" = "$(sha256sum composer.lock | cut -d " " -f 1)"'
        if ($LASTEXITCODE) { throw 'Vendor DEV absent ou incompatible avec composer.lock.' }
    }
    docker @compose up -d --no-build --pull never --wait --wait-timeout 90
    if ($LASTEXITCODE) { throw 'Check local service health.' }
    Write-Output 'http://127.0.0.1:8000/'
} finally {
    Pop-Location
}
