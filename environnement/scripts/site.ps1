param(
    [Parameter(Position=0)]
    [ValidateSet('help','config','doctor','apply','build','install','start','update','rollback','stop','restart','status','logs','worker','scheduler','stop-worker','stop-scheduler','node','composer','node-start','node-stop','node-restart','node-debug','node-status','node-rebuild','node-version','node-install','node-update','node-outdated','node-build','node-audit','node-shell','node-logs','composer-version','composer-install','composer-update','composer-outdated','composer-audit','composer-shell')]
    [string]$Action = 'help',
    [Parameter(Position=1)]
    [string]$Config,
    [ValidateSet('default','check','full','assets','composer','confirm-compatible')]
    [string]$Mode = 'default',
    [Parameter(Position=2)]
    [string]$ToolConfig
)
$ErrorActionPreference = 'Stop'
if ($Action -in 'node','composer') {
    $allowed = if ($Action -eq 'node') { @('start','stop','restart','debug','status','rebuild','version','install','update','outdated','build','audit','shell','logs') } else { @('version','install','update','outdated','audit','shell') }
    if ($Config -notin $allowed) { throw 'Sous-commande Node ou Composer invalide.' }
    $Action = "$Action-$Config"
    $Config = $ToolConfig
} elseif ($ToolConfig) {
    # Conserver l'ancien appel positionnel update/rollback CONFIG MODE.
    if ($Action -in 'update','rollback' -and $Mode -eq 'default' -and $ToolConfig -in 'default','check','full','assets','composer','confirm-compatible') {
        $Mode = $ToolConfig
    } else { throw 'Argument supplémentaire invalide.' }
}

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$resolvedConfig = if ([string]::IsNullOrWhiteSpace($Config)) { $null } else { (Resolve-Path -LiteralPath $Config -ErrorAction Stop).Path }
$savedEnv = @{}
foreach ($key in 'SITE_ENV','APP_ENV','JDGENEST_ENV') { $savedEnv[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
Push-Location $root
try {
    $isLocal = [string]::IsNullOrWhiteSpace($Config)
    # SITE_ENV and APP_ENV are aliases; reject conflicting profiles.
    $envFile = if ($resolvedConfig) { $resolvedConfig } else { Join-Path $root '.env' }
    $values = @{}
    if (Test-Path -LiteralPath $envFile -PathType Leaf) {
        foreach ($line in Get-Content -LiteralPath $envFile -Encoding UTF8) {
            if ($line -match '^\s*(SITE_ENV|APP_ENV)\s*=\s*([^#]*)') {
                $values[$Matches[1]] = $Matches[2].Trim().Trim([char]34,[char]39).ToLowerInvariant()
            }
        }
    }
    $profiles = @()
    foreach ($key in 'SITE_ENV','APP_ENV') {
        if (-not $values[$key]) { continue }
        switch ($values[$key]) {
            { $_ -in 'local','dev','development' } { $profiles += 'dev' }
            { $_ -in 'prod','production' } { $profiles += 'prod' }
            default { throw "Invalid environment: $key" }
        }
    }
    if ($profiles -contains 'dev' -and $profiles -contains 'prod') { throw 'SITE_ENV and APP_ENV conflict.' }
    if ($Action -ne 'help' -and $profiles.Count -eq 0 -and (Test-Path -LiteralPath $envFile)) { throw 'SITE_ENV or APP_ENV required.' }
    $profile = if ($profiles -contains 'prod') { 'prod' } else { 'dev' }
    if ($Action -eq 'help') {
        Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/aide.txt') -Encoding UTF8
        if ($profiles -contains 'dev') {
            $devHelp = Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/aide-dev.txt'
            if (Test-Path -LiteralPath $devHelp -PathType Leaf) {
                Get-Content -LiteralPath $devHelp -Encoding UTF8
            } else {
                Write-Output 'DEV : node {start|stop|restart|debug|status|rebuild|version|install|update|outdated|build|audit|shell|logs}'
                Write-Output 'DEV : composer {version|install|update|outdated|audit|shell}'
                Write-Output 'Alias : node-install, composer-install, etc.'
            }
        }
        exit 0
    }
    if ($Action -match '^(node|composer)-' -and $profile -ne 'dev') {
        throw 'Commande réservée au développement.'
    }
    $env:SITE_ENV = if ($profile -eq 'prod') { 'production' } else { 'local' }
    $env:APP_ENV = $env:SITE_ENV
    $env:JDGENEST_ENV = $profile
    if ($Action -in 'doctor','apply','install','start','restart','rollback','worker','scheduler' -or
        ($Action -eq 'update' -and $Mode -ne 'check')) {
        # Only read storage settings; never print or evaluate the env file.
        $mountValues = @{}
        if (Test-Path -LiteralPath $envFile -PathType Leaf) {
            foreach ($line in Get-Content -LiteralPath $envFile -Encoding UTF8) {
                if ($line -match '^\s*(DATABASE_MOUNT_TYPE|DATABASE_MOUNT_SOURCE|STORAGE_MOUNT_TYPE|STORAGE_MOUNT_SOURCE|IMAGES_MOUNT_TYPE|IMAGES_MOUNT_SOURCE|JDGENEST_RESTART_POLICY)\s*=\s*([^#]*)') {
                    $mountValues[$Matches[1]] = $Matches[2].Trim().Trim([char]34,[char]39)
                }
            }
        }
        foreach ($key in @($mountValues.Keys) + @('DATABASE_MOUNT_TYPE','DATABASE_MOUNT_SOURCE','STORAGE_MOUNT_TYPE','STORAGE_MOUNT_SOURCE','IMAGES_MOUNT_TYPE','IMAGES_MOUNT_SOURCE','JDGENEST_RESTART_POLICY')) {
            $processValue = [Environment]::GetEnvironmentVariable($key, 'Process')
            if ($null -ne $processValue) { $mountValues[$key] = $processValue }
        }
        foreach ($prefix in 'DATABASE','STORAGE','IMAGES') {
            $type = $mountValues["${prefix}_MOUNT_TYPE"]
            if (-not $type) { $type = 'volume' }
            if ($type -notin 'volume','bind') { throw "Type de montage invalide : $prefix" }
            if ($type -eq 'bind') {
                $source = $mountValues["${prefix}_MOUNT_SOURCE"]
                if ($mountValues['JDGENEST_RESTART_POLICY'] -ne 'no') { throw 'Les chemins externes exigent JDGENEST_RESTART_POLICY=no.' }
                if (-not $source -or -not [IO.Path]::IsPathRooted($source) -or -not (Test-Path -LiteralPath $source -PathType Container)) {
                    throw "Répertoire de données absent ou chemin non absolu : $prefix"
                }
            }
        }
    }
    if ($profile -eq 'prod' -and -not $resolvedConfig) {
        throw 'Windows local launcher supports DEV only. Use the server Bash launcher for PROD.'
    }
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
            '-f','docker-compose.yml','-f',"environnement/$profile.yml",'-f','environnement/async.yml')
        if ($profile -eq 'dev') { $compose += @('-f','environnement/async-dev.yml') }
    }
    $secretMode = & "$PSScriptRoot/secret-mode.ps1" $(if ($resolvedConfig) { $resolvedConfig } else { '.env' })
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml",'-f','environnement/config/mail-secret-async.yml') }
    $services = @('site','web')
    $buildServices = @('site','web')
    if ($profile -eq 'dev') {
        $services += 'node'
        $buildServices += @('node','composer')
    }
    function Start-DevNode {
        if ($profile -eq 'dev') {
            docker @compose up -d --wait --no-build node
            if ($LASTEXITCODE) { throw 'Démarrage de Vite impossible.' }
        }
    }
    function Invoke-ComposerTool {
        docker @compose run --rm --no-deps -T composer @args
        if ($LASTEXITCODE) { throw "Composer a échoué (code $LASTEXITCODE)." }
    }
    function Test-SitePermissions {
        docker @compose run --rm -T --no-deps --pull never --entrypoint sh site /usr/local/bin/check-site-permissions
        if ($LASTEXITCODE) { throw 'Contrôle du site impossible : consulter les erreurs Docker ou les permissions affichées ci-dessus.' }
        docker @compose run --rm -T --no-deps --pull never --entrypoint sh web /docker-entrypoint.d/40-check-permissions.sh
        if ($LASTEXITCODE) { throw 'Contrôle du serveur web impossible : consulter les erreurs Docker ou les permissions affichées ci-dessus.' }
    }
    switch ($Action) {
        'config' { docker @compose --profile worker --profile scheduler config --quiet }
        { $_ -in 'doctor','apply' } {
            $checkOnly = $Action -eq 'doctor'
            if ($isLocal) {
                if (-not (Test-Path -LiteralPath '.env' -PathType Leaf)) { throw 'Exécuter jdgenest init avant cette commande.' }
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
                docker @compose exec -T web sh /docker-entrypoint.d/40-check-permissions.sh
                if ($LASTEXITCODE) { throw 'Permissions de lecture Nginx insuffisantes.' }
                docker @compose exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
                if ($LASTEXITCODE) { throw 'Contrôle Nginx échoué.' }
                if ($profile -eq 'dev') {
                    docker @compose exec -T node node --version
                    if ($LASTEXITCODE) { throw 'Node indisponible.' }
                    docker @compose exec -T node pnpm --version
                    if ($LASTEXITCODE) { throw 'pnpm indisponible.' }
                    docker @compose exec -T node node -e "fetch('http://127.0.0.1:5173/@vite/client').then(r=>{if(!r.ok)process.exit(1)}).catch(()=>process.exit(1))"
                    if ($LASTEXITCODE) { throw 'Vite indisponible.' }
                    Invoke-ComposerTool --version
                }
                Write-Output 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.' 
            } else {
                Test-SitePermissions
                $running = @(docker @compose --profile worker --profile scheduler ps --status running --services)
                if ($LASTEXITCODE) { throw 'Services indisponibles.' }
                if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
                else { docker @compose up -d --wait --no-build site web }
                if ($LASTEXITCODE) { throw 'Application de la configuration impossible.' }
                Start-DevNode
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
            docker @compose build @buildServices
            if ($LASTEXITCODE) { throw 'Construction des images impossible.' }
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
            docker @compose build @buildServices
            if ($LASTEXITCODE) { throw 'Construction des images impossible.' }
            Test-SitePermissions
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build site web }
            if ($LASTEXITCODE) { throw 'Démarrage des services impossible.' }
            Start-DevNode
            Write-Output 'Installation des services terminée. Aucune migration de base de données n''a été exécutée.'
        }
        'start' {
            if ($isLocal) { & "$PSScriptRoot\init.ps1" }
            else { & "$PSScriptRoot\init.ps1" $settings }
            if ($LASTEXITCODE) { throw 'Invalid prerequisites.' }
            Test-SitePermissions
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build site web }
            if ($LASTEXITCODE) { throw 'Démarrage des services impossible.' }
            Start-DevNode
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
                git merge --ff-only '@{upstream}'
                if ($LASTEXITCODE) { throw 'Avance rapide Git impossible.' }
                $after = git rev-parse HEAD
                if ($LASTEXITCODE) { throw 'Révision Git illisible.' }
                if ($before -ne $after) {
                    & $PSCommandPath update -Mode $Mode
                    exit $LASTEXITCODE
                }
            }
            docker @compose --profile worker --profile scheduler config --quiet
            if ($LASTEXITCODE) { throw 'Configuration Compose invalide.' }
            $running = @(docker @compose --profile worker --profile scheduler ps --status running --services)
            if ($LASTEXITCODE) { throw 'Impossible de vérifier les services Docker.' }
            $images = @(docker @compose config --images)
            if ($LASTEXITCODE -or $images -notcontains 'jdgenest-site:dev' -or $images -notcontains 'jdgenest-web:dev') {
                throw 'Local update requires RELEASE=dev.'
            }
            if ($Action -eq 'update') {
                $candidateCompose = $compose + @('-f','environnement/candidate.yml')
                switch ($Mode) {
                    'full' {
                        docker @candidateCompose build --pull --no-cache site web
                        if ($LASTEXITCODE) { throw 'Reconstruction complète impossible.' }
                    }
                    { $_ -in 'assets','composer' } {
                        $stage = if ($Mode -eq 'assets') { 'assets' } else { 'deps' }
                        foreach ($service in 'site','web') {
                            $buildArgs = @('buildx','build','--load','--build-arg','INSTALL_DEV=true',
                                '--target',$service,'-f','environnement/Dockerfile','-t',"jdgenest-${service}:dev-candidate")
                            # Refresh shared stages once; web reuses the refreshed cache.
                            if ($service -eq 'site') { $buildArgs += @('--no-cache-filter',$stage) }
                            $buildArgs += '.'
                            docker @buildArgs
                            if ($LASTEXITCODE) { throw "Construction impossible : $service" }
                        }
                    }
                    default {
                        docker @candidateCompose build site web
                        if ($LASTEXITCODE) { throw 'Construction des images candidates impossible.' }
                    }
                }
                $source = 'dev-candidate'
            } else {
                $source = 'dev-previous'
                Write-Output 'Retour aux images précédentes. Les fichiers montés et la base restent inchangés.'
            }
            $next = @{}
            $previous = @{}
            foreach ($service in 'site','web') {
                $next[$service] = docker image inspect --format '{{.Id}}' "jdgenest-${service}:$source"
                if ($LASTEXITCODE -or !$next[$service]) { throw "Image indisponible : $service ($source)" }
                if ($Action -eq 'update') {
                    $container = docker @compose ps -a -q $service
                    if ($LASTEXITCODE) { throw "Conteneur illisible : $service" }
                    if ($container) {
                        $previous[$service] = docker inspect --format '{{.Image}}' $container
                    } else {
                        $previous[$service] = docker image inspect --format '{{.Id}}' "jdgenest-${service}:dev"
                    }
                    if ($LASTEXITCODE -or !$previous[$service]) { throw "Image initiale absente : utiliser install." }
                }
            }
            if ($Action -eq 'update' -and ($previous.site -ne $next.site -or $previous.web -ne $next.web)) {
                foreach ($service in 'site','web') {
                    docker image tag $previous[$service] "jdgenest-${service}:dev-previous"
                    if ($LASTEXITCODE) { throw "Sauvegarde impossible : $service" }
                }
            }
            foreach ($service in 'site','web') {
                docker image tag $next[$service] "jdgenest-${service}:dev"
                if ($LASTEXITCODE) { throw "Activation impossible : $service" }
            }
            & "$PSScriptRoot\demarrer.ps1"
            if ($LASTEXITCODE) { throw 'Mise à jour du site impossible.' }
            foreach ($service in 'worker','scheduler') {
                if ($running -contains $service) {
                    & "$PSScriptRoot\demarrer-taches.ps1" -Service $service
                    if ($LASTEXITCODE) { throw "Actualisation impossible : $service" }
                }
            }
            if ($Action -eq 'update' -and $profile -eq 'dev') {
                docker @compose build node composer
                if ($LASTEXITCODE) { throw 'Construction des outils DEV impossible.' }
                Start-DevNode
            }
            Write-Output 'Images locales appliquées. Aucune migration automatique.'
        }
        'stop' { docker @compose --profile worker --profile scheduler stop }
        'restart' {
            if ($isLocal) {
                docker @compose stop @services
                if ($LASTEXITCODE) { throw 'Arrêt impossible.' }
                & "$PSScriptRoot\demarrer.ps1"
                if ($LASTEXITCODE) { throw 'Redémarrage du site impossible.' }
                Start-DevNode
            } else { docker @compose restart @services }
        }
        'node-start' { Start-DevNode }
        'node-stop' { docker @compose stop node }
        'node-restart' {
            docker @compose stop node
            if ($LASTEXITCODE) { throw 'Arrêt de Vite impossible.' }
            Start-DevNode
        }
        'node-debug' {
            docker @compose stop node
            if ($LASTEXITCODE) { throw 'Arrêt de Vite impossible.' }
            Write-Host 'Vite en mode debug (Ctrl+C pour quitter, puis node start pour revenir au mode normal).'
            docker @compose run --rm --service-ports --no-deps node sh -ec 'for dir in /src /src/public /src/node_modules /pnpm/store; do [ -d $dir ] && [ -w $dir ] && [ -x $dir ] || { echo Node-permission-insuffisante:$dir >&2; exit 1; }; done; rm -f public/hot; pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store; exec pnpm dev --host 0.0.0.0 --strictPort --debug'
        }
        'node-status' { docker @compose ps -a node }
        'node-rebuild' { docker @compose up -d --build --force-recreate --wait node }
        'node-version' {
            docker @compose exec -T node node --version
            if ($LASTEXITCODE) { throw 'Node indisponible.' }
            docker @compose exec -T node pnpm --version
        }
        'node-install' { docker @compose exec -T node pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store }
        'node-update' { docker @compose exec -T node pnpm update --ignore-scripts --store-dir=/pnpm/store }
        'node-outdated' { docker @compose exec -T node pnpm outdated }
        'node-build' { docker @compose exec -T node pnpm build }
        'node-audit' { docker @compose exec -T node pnpm audit }
        'node-shell' { docker @compose exec node sh }
        'node-logs' { docker @compose logs --tail=100 -f node }
        'composer-version' { Invoke-ComposerTool --version }
        'composer-install' { Invoke-ComposerTool install --no-interaction --no-plugins --no-scripts --prefer-dist }
        'composer-update' { Invoke-ComposerTool update --no-interaction --no-plugins --no-scripts --prefer-dist }
        'composer-outdated' { Invoke-ComposerTool outdated --locked }
        'composer-audit' { Invoke-ComposerTool audit --locked }
        'composer-shell' { docker @compose run --rm --no-deps --entrypoint sh composer -i }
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
    foreach ($key in $savedEnv.Keys) { [Environment]::SetEnvironmentVariable($key, $savedEnv[$key], 'Process') }
    Pop-Location
}
