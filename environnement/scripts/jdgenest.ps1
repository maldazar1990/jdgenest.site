param(
    [Parameter(Position=0)]
    [ValidateSet('help','config','doctor','apply','build','install','start','update','rollback','stop','restart','status','logs','worker','scheduler','stop-worker','stop-scheduler')]
    [string]$Action = 'help',
    [Parameter(Position=1)]
    [string]$Config,
    [ValidateSet('default','check','full','assets','composer','confirm-compatible')]
    [string]$Mode = 'default'
)
$ErrorActionPreference = 'Stop'
# Accept the same public options as Bash, while preserving -Mode.
if ($Config -like '--*') {
    $requested = $Config.Substring(2)
    if ($Mode -ne 'default' -or $requested -notin @('check','full','assets','composer','confirm-compatible')) { throw 'Option invalide.' }
    $Mode = $requested
    $Config = $null
}
if (($Action -eq 'rollback' -and $Mode -ne 'confirm-compatible') -or
    ($Action -eq 'update' -and $Mode -eq 'confirm-compatible') -or
    ($Action -notin @('update','rollback') -and $Mode -ne 'default')) { throw 'Option incompatible avec la commande.' }

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$resolvedConfig = if ([string]::IsNullOrWhiteSpace($Config)) { $null } else { (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path }
Push-Location $root
try {
    if ($Action -eq 'help') {
        Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/aide.txt') -Encoding UTF8
        exit 0
    }
    $isLocal = [string]::IsNullOrWhiteSpace($Config)
    if ($Action -eq 'install' -and -not $isLocal) {
        $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
        & $bash (Join-Path $root 'jdgenest.sh').Replace('\','/') install $resolvedConfig.Replace('\','/')
        exit $LASTEXITCODE
    }
    if ($Action -in 'update','rollback') {
        if (($Action -eq 'rollback') -ne ($Mode -eq 'confirm-compatible')) {
            throw 'Rollback des images uniquement : vérifier la compatibilité puis utiliser rollback --confirm-compatible.'
        }
        if (-not $isLocal) {
            $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
            $serverArgs = @($Action)
            if ($Mode -ne 'default') { $serverArgs += "--$Mode" }
            $serverArgs += $resolvedConfig.Replace('\','/')
            & $bash (Join-Path $root 'jdgenest.sh').Replace('\','/') @serverArgs
            exit $LASTEXITCODE
        }
        if ($Mode -ne 'check' -and ((docker context show) -ne 'desktop-linux' -or $env:DOCKER_HOST)) {
            throw 'Local Docker Desktop required.'
        }
    }
    if ($isLocal) {
        $compose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults')
        if (Test-Path -LiteralPath '.env') { $compose += @('--env-file','.env') }
        $compose += @('-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml','-f','environnement/async.yml','-f','environnement/async-dev.yml')
    } else {
        $settings = $resolvedConfig
        $compose = @('compose','--project-directory','.','--env-file',$settings,
            '-f','docker-compose.yml','-f','environnement/async.yml')
    }
    $secretMode = & "$PSScriptRoot/secret-mode.ps1" $(if ($resolvedConfig) { $resolvedConfig } else { '.env' })
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml",'-f','environnement/config/mail-secret-async.yml') }
    switch ($Action) {
        'config' { docker @compose --profile worker --profile scheduler config --quiet }
        { $_ -in 'doctor','apply' } {
            $checkOnly = $Action -eq 'doctor'
            if ($isLocal) {
                if (-not (Test-Path -LiteralPath '.env' -PathType Leaf)) { throw 'Exécuter jdgenest install avant cette commande.' }
                & "$PSScriptRoot\init.ps1" -CheckOnly:$checkOnly
            } else { & "$PSScriptRoot\init.ps1" $settings -CheckOnly:$checkOnly }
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
            docker @compose build site web
        }
        'install' {
            if ($isLocal) { & "$PSScriptRoot\init.ps1" }
            else { & "$PSScriptRoot\init.ps1" $settings }
            if ($LASTEXITCODE) { throw 'Prérequis manquants ou configuration invalide.' }
            if ($isLocal) {
                # init may have just created .env; use the same settings for build and start.
                $compose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults','--env-file','.env',
                    '-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml','-f','environnement/async.yml','-f','environnement/async-dev.yml')
                $secretMode = & "$PSScriptRoot/secret-mode.ps1" $(if ($resolvedConfig) { $resolvedConfig } else { '.env' })
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml",'-f','environnement/config/mail-secret-async.yml') }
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
            if ($isLocal) { & "$PSScriptRoot\init.ps1" }
            else { & "$PSScriptRoot\init.ps1" $settings }
            if ($LASTEXITCODE) { throw 'Invalid prerequisites.' }
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build site web }
        }
        { $_ -in 'update','rollback' } {
            if ($Action -eq 'update') {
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
                git merge-base --is-ancestor HEAD '@{upstream}'
                if ($LASTEXITCODE) { throw 'La branche locale ne peut pas avancer directement vers la branche distante.' }
                if ($Mode -eq 'check') {
                    git diff --stat HEAD '@{upstream}'
                    if ($LASTEXITCODE) { throw 'Comparaison Git impossible.' }
                    Write-Output 'Comparaison terminée sans fusion ni déploiement.'
                    exit 0
                }
                git diff --quiet HEAD '@{upstream}' -- docker-compose.yml environnement
                if ($LASTEXITCODE) { throw 'Configuration ou scripts modifies : integrer manuellement avant update.' }
                git merge --ff-only '@{upstream}'
                if ($LASTEXITCODE) { throw 'Avance rapide Git impossible.' }
                $after = git rev-parse HEAD
                if ($LASTEXITCODE) { throw 'Révision Git illisible.' }

            }
            docker @compose --profile worker --profile scheduler config --quiet
            if ($LASTEXITCODE) { throw 'Configuration Compose invalide.' }
            $running = @(docker @compose --profile worker --profile scheduler ps --status running --services)
            if ($LASTEXITCODE) { throw 'Impossible de vérifier les services Docker.' }
            $images = @(docker @compose config --images)
            if ($LASTEXITCODE -or $images -notcontains 'jdgenest-site:dev' -or $images -notcontains 'jdgenest-web:dev') {
                throw 'Local update requires RELEASE=dev.'
            }
            $previous = @{}
            $next = @{}
            foreach ($service in 'site','web') {
                $container = docker @compose ps -q $service
                if ($LASTEXITCODE -or !$container) { throw "Service actif requis : $service" }
                $previous[$service] = docker inspect --format '{{.Image}}' $container
                if ($LASTEXITCODE -or !$previous[$service]) { throw "Image initiale introuvable : $service" }
                docker image inspect $previous[$service] | Out-Null
                if ($LASTEXITCODE) { throw "Image initiale indisponible : $service. Reinstaller avant update." }
            }
            foreach ($service in 'site','web') {
                docker image tag $previous[$service] "jdgenest-${service}:dev-recovery"
                if ($LASTEXITCODE) { throw "Sauvegarde impossible : $service" }
            }
            if ($Action -eq 'update') {
                $candidate = $compose + @('-f','environnement/candidate.yml')
                $flags = @()
                if ($Mode -eq 'full') { $flags = @('--pull','--no-cache') }
                if ($Mode -in @('assets','composer')) {
                    $stage = if ($Mode -eq 'assets') { 'assets' } else { 'deps' }
                    foreach ($service in 'site','web') {
                        docker buildx build --load --no-cache-filter $stage --build-arg INSTALL_DEV=true --target $service -f environnement/Dockerfile -t "jdgenest-${service}:dev-candidate" .
                        if ($LASTEXITCODE) { throw "Construction impossible : $service" }
                    }
                } else {
                    docker @candidate build @flags site web
                    if ($LASTEXITCODE) { throw 'Construction impossible.' }
                }
                $source = 'dev-candidate'
            } else { $source = 'dev-previous' }
            foreach ($service in 'site','web') {
                $next[$service] = docker image inspect --format '{{.Id}}' "jdgenest-${service}:$source"
                if ($LASTEXITCODE -or !$next[$service]) { throw "Image indisponible : $service ($source)" }
            }
            if ($next.site -eq $previous.site -and $next.web -eq $previous.web) { Write-Output 'Images deja actives.'; break }
            function Activate-Pair($pair) {
                foreach ($service in 'site','web') {
                    docker image tag $pair[$service] "jdgenest-${service}:dev"
                    if ($LASTEXITCODE) { throw "Activation impossible : $service" }
                }
                & "$PSScriptRoot\demarrer.ps1"
                if ($LASTEXITCODE) { throw 'Demarrage impossible.' }
                foreach ($service in 'worker','scheduler') {
                    if ($running -contains $service) {
                        & "$PSScriptRoot\demarrer-taches.ps1" -Service $service
                        if ($LASTEXITCODE) { throw "Actualisation impossible : $service" }
                    }
                }
                docker @compose exec -T site sh /usr/local/bin/site-start php /srv/site/health.php
                if ($LASTEXITCODE) { throw 'Controle Laravel echoue.' }
                docker @compose exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
                if ($LASTEXITCODE) { throw 'Controle Nginx echoue.' }
            }
            try { Activate-Pair $next }
            catch {
                $failure = $_
                try { Activate-Pair $previous }
                catch { throw "Reprise en echec : $_. Images dev-recovery conservees." }
                throw "Activation en echec : $failure. Images initiales reactivees; Git et donnees non restaures."
            }
            foreach ($service in 'site','web') {
                docker image tag $previous[$service] "jdgenest-${service}:dev-previous"
                if ($LASTEXITCODE) { throw 'Activation reussie mais sauvegarde previous incomplete; recovery conserve.' }
            }
            Write-Output 'Images locales appliquées. Aucune migration automatique.'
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