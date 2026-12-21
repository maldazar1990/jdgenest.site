param([ValidateSet('worker','scheduler')][string]$Service = 'worker')
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    if ((docker context show) -ne 'desktop-linux' -or $env:DOCKER_HOST) {
        throw 'Local Docker Desktop required.'
    }
    $argsCompose = @('compose','--project-directory','.','--env-file','environnement/dev.defaults',
        '-p','jdgenest-dev','-f','environnement/services.yml','-f','environnement/dev.yml',
        '-f','environnement/async.yml','-f','environnement/async-dev.yml','--profile',$Service)
    docker @argsCompose up -d --no-build --no-deps $Service
    if ($LASTEXITCODE) { throw 'Background service could not start.' }
    $id = docker @argsCompose ps -q $Service
    if (!$id -or (docker inspect --format '{{.Name}}' $id) -ne "/jdgenest-dev-$Service-1") {
        throw 'Unexpected container.'
    }
    $file = Join-Path $env:LOCALAPPDATA 'JDGenestLocal\docker-dev\app_key.dpapi'
    $secret = ConvertTo-SecureString ([IO.File]::ReadAllText($file))
    try {
        $OutputEncoding = [Text.UTF8Encoding]::new($false)
        ([pscredential]::new('local',$secret)).GetNetworkCredential().Password |
            docker exec -i $id php /usr/local/bin/receive-key.php
        if ($LASTEXITCODE) { throw 'Cannot initialize background service key.' }
    } finally {
        $secret.Dispose()
    }
    Write-Output "$Service started"
} finally {
    Pop-Location
}
