param(
    [Parameter(Position=0)]
    [ValidateSet('help','config','build','start','stop','restart','status','logs','worker','scheduler','stop-worker','stop-scheduler')]
    [string]$Action = 'help',
    [Parameter(Position=1)]
    [string]$Config
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    if ($Action -eq 'help') {
        Get-Content -LiteralPath (Join-Path $PSScriptRoot 'aide.txt') -Encoding UTF8
        exit 0
    }
    $isLocal = [string]::IsNullOrWhiteSpace($Config)
    if ($isLocal) {
        $compose = @('compose','--project-directory','.','--env-file','environnement/dev.defaults',
            '-p','jdgenest-dev','-f','environnement/services.yml','-f','environnement/dev.yml',
            '-f','environnement/async.yml','-f','environnement/async-dev.yml')
    } else {
        $settings = (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path
        $compose = @('compose','--project-directory','.','--env-file',$settings,
            '-f','environnement/services.yml','-f','environnement/async.yml')
    }
    switch ($Action) {
        'config' { docker @compose --profile worker --profile scheduler config --quiet }
        'build' {
            if ($isLocal) { & "$PSScriptRoot\construire.ps1" }
            else { docker @compose build site web }
        }
        'start' {
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build site web }
        }
        'stop' { docker @compose --profile worker --profile scheduler stop }
        'restart' {
            if ($isLocal) {
                docker @compose stop site web
                if ($LASTEXITCODE) { throw 'Arrêt impossible.' }
                & "$PSScriptRoot\demarrer.ps1"
            } else { docker @compose restart site web }
        }
        'status' { docker @compose --profile worker --profile scheduler ps }
        'logs' { docker @compose --profile worker --profile scheduler logs --tail=100 }
        { $_ -in 'worker','scheduler' } {
            if ($isLocal) { & "$PSScriptRoot\demarrer-taches.ps1" -Service $Action }
            else { docker @compose --profile $Action up -d --no-build $Action }
        }
        { $_ -in 'stop-worker','stop-scheduler' } {
            $service = $Action.Substring(5)
            docker @compose --profile $service stop $service
        }
    }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    Pop-Location
}
