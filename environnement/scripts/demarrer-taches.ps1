param([ValidateSet('worker','scheduler')][string]$Service = 'worker')
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
try {
    if ((docker context show) -ne 'desktop-linux' -or $env:DOCKER_HOST) {
        throw 'Local Docker Desktop required.'
    }
    $argsCompose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults',
        '-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml',
        '-f','environnement/async.yml','-f','environnement/async-dev.yml','--profile',$Service)
    if (Test-Path -LiteralPath '.env') { $argsCompose += @('--env-file','.env') }
    if ($env:JDGENEST_DEV_VENDOR -eq '1') { $argsCompose += @('-f','environnement/dev-vendor.yml') }
    $secretMode = & "$PSScriptRoot/secret-mode.ps1"
    $argsCompose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $argsCompose += @('-f',"environnement/config/mail-secret-$secretMode.yml",'-f','environnement/config/mail-secret-async.yml') }
    if ($env:JDGENEST_DEV_VENDOR -eq '1') {
        docker @argsCompose --profile tools run --rm --no-deps --pull never -T --entrypoint sh composer -ec 'test -f vendor/autoload.php && test -f vendor/.jdgenest-lock.sha256 && test "$(cat vendor/.jdgenest-lock.sha256)" = "$(sha256sum composer.lock | cut -d " " -f 1)"'
        if ($LASTEXITCODE) { throw 'Vendor DEV absent ou incompatible avec composer.lock.' }
    }
    docker @argsCompose up -d --no-build --pull never --no-deps $Service
    if ($LASTEXITCODE) { throw 'Background service could not start.' }
    Write-Output "$Service started"
} finally {
    Pop-Location
}
