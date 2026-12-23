param(
    [Parameter(Position=0)]
    [ValidateSet('help','config','doctor','apply','build','install','start','update','stop','restart','status','logs','worker','scheduler','stop-worker','stop-scheduler')]
    [string]$Action = 'help',
    [Parameter(Position=1)]
    [string]$Config
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$resolvedConfig = if ([string]::IsNullOrWhiteSpace($Config)) { $null } else { (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path }
Push-Location $root
try {
    if ($Action -eq 'help') {
        Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/aide.txt') -Encoding UTF8
        exit 0
    }
    $isLocal = [string]::IsNullOrWhiteSpace($Config)
    if ($isLocal) {
        $compose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults')
        if (Test-Path -LiteralPath '.env') { $compose += @('--env-file','.env') }
        $compose += @('-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml','-f','environnement/async.yml','-f','environnement/async-dev.yml')
    } else {
        $settings = $resolvedConfig
        $compose = @('compose','--project-directory','.','--env-file',$settings,
            '-f','docker-compose.yml','-f','environnement/async.yml')
    }
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f','environnement/config/mail-secret.yml','-f','environnement/config/mail-secret-async.yml') }
    switch ($Action) {
        'config' { docker @compose --profile worker --profile scheduler config --quiet }
        { $_ -in 'doctor','apply' } {
            if ($isLocal) {
                if (-not (Test-Path -LiteralPath '.env' -PathType Leaf)) { throw 'Exécuter jdgenest init avant cette commande.' }
                & "$PSScriptRoot\init.ps1"
            } else { & "$PSScriptRoot\init.ps1" $settings }
            if ($LASTEXITCODE) { throw 'Prérequis invalides.' }
            docker @compose --profile worker --profile scheduler config --quiet
            if ($LASTEXITCODE) { throw 'Configuration Compose invalide.' }
            if ($Action -eq 'doctor') {
                docker @compose --profile worker --profile scheduler ps
                if ($LASTEXITCODE) { throw 'Statut Docker indisponible.' }
                docker @compose exec -T site sh /usr/local/bin/site-start php /srv/site/health.php
                if ($LASTEXITCODE) { throw 'Contrôle Laravel, MariaDB ou Redis échoué.' }
                docker @compose exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
                if ($LASTEXITCODE) { throw 'Contrôle Nginx échoué.' }
                Write-Output 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.'
            } else {
                $running = @(docker @compose --profile worker --profile scheduler ps --status running --services)
                if ($LASTEXITCODE) { throw 'Services indisponibles.' }
                if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
                else { docker @compose up -d --wait --no-build site web }
                if ($LASTEXITCODE) { throw 'Application de la configuration impossible.' }
                foreach ($service in @('worker','scheduler')) {
                    if ($running -contains $service) {
                        if ($isLocal) { & "$PSScriptRoot\demarrer-taches.ps1" -Service $service }
                        else { docker @compose --profile $service up -d --no-build $service }
                        if ($LASTEXITCODE) { throw "Actualisation impossible : $service" }
                    }
                }
            }
        }
        'build' {
            if ($isLocal) { & "$PSScriptRoot\construire.ps1" }
            else { docker @compose build site web }
        }
        'install' {
            if ($isLocal) { & "$PSScriptRoot\init.ps1" }
            else { & "$PSScriptRoot\init.ps1" $settings }
            if ($LASTEXITCODE) { throw 'Prérequis manquants ou configuration invalide.' }
            if ($isLocal) {
                # init may have just created .env; use the same settings for build and start.
                $compose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults','--env-file','.env',
                    '-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml','-f','environnement/async.yml','-f','environnement/async-dev.yml')
                if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f','environnement/config/mail-secret.yml','-f','environnement/config/mail-secret-async.yml') }
            }
            docker @compose --profile worker --profile scheduler config --quiet
            if ($LASTEXITCODE) { throw 'Configuration Compose invalide.' }
            docker @compose build site web
            if ($LASTEXITCODE) { throw 'Construction des images impossible.' }
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build site web }
            if ($LASTEXITCODE) { throw 'Démarrage des services impossible.' }
            Write-Output 'Installation des services terminée. Aucune migration de base de données n’a été exécutée.'
        }
        'start' {
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build site web }
        }
        'update' {
            git symbolic-ref --quiet HEAD | Out-Null
            if ($LASTEXITCODE) { throw 'Une branche Git active est requise.' }
            $changes = @(git status --porcelain --untracked-files=all)
            if ($LASTEXITCODE -or $changes.Count -gt 0) { throw 'Le dépôt contient des modifications ou son état est illisible : mise à jour annulée.' }
            git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' | Out-Null
            if ($LASTEXITCODE) { throw 'Aucune branche distante suivie.' }
            $before = git rev-parse HEAD
            if ($LASTEXITCODE) { throw 'Révision Git illisible.' }
            git fetch
            if ($LASTEXITCODE) { throw 'Récupération Git impossible.' }
            git merge --ff-only '@{upstream}'
            if ($LASTEXITCODE) { throw 'Avance rapide Git impossible.' }
            $after = git rev-parse HEAD
            if ($LASTEXITCODE) { throw 'Révision Git illisible.' }
            if ($before -ne $after) {
                if ($isLocal) { & "$PSScriptRoot\site.ps1" update }
                else { & "$PSScriptRoot\site.ps1" update $settings }
                exit $LASTEXITCODE
            }
            docker @compose --profile worker --profile scheduler config --quiet
            if ($LASTEXITCODE) { throw 'Configuration Compose invalide.' }
            $running = @(docker @compose --profile worker --profile scheduler ps --status running --services)
            if ($LASTEXITCODE) { throw 'Impossible de vérifier les services Docker.' }
            Write-Output 'Vérifier les migrations et la sauvegarde avant la mise à jour ; aucune migration automatique.'
            if ($running -contains 'worker' -or $running -contains 'scheduler') {
                Write-Output 'Un worker ou scheduler est actif : il ne sera pas recréé automatiquement.'
            }
            docker @compose pull db redis
            if ($LASTEXITCODE) { throw 'Téléchargement des images de services impossible.' }
            if ($isLocal) {
                & "$PSScriptRoot\construire.ps1" -Pull -NoCache
                & "$PSScriptRoot\demarrer.ps1"
            } else {
                docker @compose build --pull --no-cache site web
                if ($LASTEXITCODE) { throw 'Construction impossible.' }
                docker @compose up -d --wait --no-build site web
            }
            if ($LASTEXITCODE) { throw 'Mise à jour du site impossible.' }
            Write-Output 'Mise à jour du site terminée. Vérifier les migrations et redémarrer séparément les tâches actives après revue.'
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
