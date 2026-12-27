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
                Write-Output 'DEV : images et assets publiés sur GitHub Actions ; utiliser update après publication.'
            }
        }
        exit 0
    }
    if ($Action -match '^(node|composer)-' -and ($profile -ne 'dev' -or -not $isLocal)) {
        throw 'Commande réservée au développement local.'
    }
    if ($Action -eq 'build') {
        throw 'La construction des images est réalisée par GitHub Actions.'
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
    if ($env:JDGENEST_DEV_VENDOR -eq '1') {
        if (-not $isLocal -or $profile -ne 'dev') { throw 'JDGENEST_DEV_VENDOR est réservé au développement local.' }
        $compose += @('-f','environnement/dev-vendor.yml')
    }
    $secretMode = & "$PSScriptRoot/secret-mode.ps1" $(if ($resolvedConfig) { $resolvedConfig } else { '.env' })
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml",'-f','environnement/config/mail-secret-async.yml') }
    $services = @('site','web')
    function Test-SitePermissions {
        docker @compose run --rm -T --no-deps --pull never --entrypoint sh site /usr/local/bin/check-site-permissions
        if ($LASTEXITCODE) { throw 'Contrôle du site impossible : consulter les erreurs Docker ou les permissions affichées ci-dessus.' }
        docker @compose run --rm -T --no-deps --pull never --entrypoint sh web /docker-entrypoint.d/40-check-permissions.sh
        if ($LASTEXITCODE) { throw 'Contrôle du serveur web impossible : consulter les erreurs Docker ou les permissions affichées ci-dessus.' }
    }
    function Get-PublishedPair([string]$revision, [string[]]$targets = @('site','web')) {
        if ($revision -notmatch '^[0-9a-f]{40}$') { throw 'Révision Git invalide.' }
        $branch = (git branch --show-current).Trim()
        if ($LASTEXITCODE -or $branch -ne 'dev') { throw 'La branche locale dev est requise pour les images de développement.' }
        $registry = $null
        foreach ($line in @(docker @compose config --environment)) {
            if ($line -match '^JDGENEST_GHCR=(.*)$') { $registry = $Matches[1].Trim() }
        }
        if ($LASTEXITCODE) { throw 'Configuration Compose illisible.' }
        if (-not $registry) {
            $remote = (git remote get-url origin).Trim()
            if ($LASTEXITCODE -or $remote -notmatch '^(?:https://github\.com/|git@github\.com:)([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+?)(?:\.git)?$') {
                throw 'Configurer JDGENEST_GHCR=ghcr.io/proprietaire/depot ou un remote origin GitHub.'
            }
            $registry = "ghcr.io/$($Matches[1])/$($Matches[2])".ToLowerInvariant()
        }
        if ($registry -notmatch '^ghcr\.io/[a-z0-9_.-]+/[a-z0-9_.-]+$') { throw 'Préfixe GHCR invalide.' }
        $architecture = (docker info --format '{{.Architecture}}').Trim()
        if ($LASTEXITCODE) { throw 'Architecture du moteur Docker indisponible.' }
        $arch = switch ($architecture) { { $_ -in 'x86_64','amd64' } { 'amd64' } { $_ -in 'aarch64','arm64' } { 'arm64' } default { throw 'Architecture Docker non prise en charge.' } }
        $pair = @{}
        foreach ($service in $targets) {
            if ($service -notin 'site','web','node','composer') { throw 'Service publié invalide.' }
            $reference = "${registry}-${service}:dev-$revision"
            docker pull --platform "linux/$arch" $reference | Out-Host
            if ($LASTEXITCODE) { throw "Image publiée indisponible : $service ; vérifier le workflow GitHub." }
            $inspection = docker image inspect $reference
            if ($LASTEXITCODE) { throw "Inspection de l'image impossible : $service" }
            $image = @($inspection | ConvertFrom-Json)[0]
            if ($image.Os -ne 'linux' -or $image.Architecture -ne $arch -or $image.Config.Labels.'org.opencontainers.image.revision' -ne $revision) { throw "Plateforme ou révision invalide : $service" }
            $pair[$service] = $image.Id
            if ($pair[$service] -notmatch '^sha256:[0-9a-f]{64}$') { throw "Image invalide : $service" }
        }
        return $pair
    }
    function Ensure-DevTool([string]$service) {
        if (-not $isLocal -or $profile -ne 'dev') { throw 'Les outils interactifs sont réservés au profil local de développement.' }
        if ($service -notin 'node','composer') { throw 'Outil de développement invalide.' }
        $revision = (git rev-parse HEAD).Trim()
        if ($LASTEXITCODE) { throw 'Révision Git illisible.' }
        $image = Get-PublishedPair $revision @($service)
        docker image tag $image[$service] "jdgenest-${service}:dev"
        if ($LASTEXITCODE) { throw "Préparation de l'image $service impossible." }
    }
    function Invoke-DevComposer {
        Ensure-DevTool 'composer'
        docker @compose --profile tools run --rm --no-deps --pull never -T composer @args
        if ($LASTEXITCODE) { throw "Composer a échoué (code $LASTEXITCODE)." }
    }
    function Assert-DevVendorUnused {
        $volumes = @(docker volume ls --filter 'label=com.docker.compose.project=jdgenest-dev' --filter 'label=com.docker.compose.volume=dev_vendor' --format '{{.Name}}')
        if ($LASTEXITCODE -or $volumes.Count -gt 1) { throw 'Identification du volume vendor DEV impossible.' }
        if ($volumes.Count -eq 1 -and $volumes[0]) {
            $users = @(docker ps --filter "volume=$($volumes[0])" --format '{{.ID}}')
            if ($LASTEXITCODE -or $users.Count -gt 0) { throw 'Arrêter tous les conteneurs utilisant vendor DEV avant de le modifier.' }
        }
    }
    if ($env:JDGENEST_DEV_VENDOR -eq '1' -and ($Action -in 'install','start','apply','worker','scheduler','restart','rollback' -or ($Action -eq 'update' -and $Mode -ne 'check'))) {
        docker @compose --profile tools run --rm --no-deps --pull never -T --entrypoint sh composer -ec 'test -f vendor/autoload.php && test -f vendor/.jdgenest-lock.sha256 && test "$(cat vendor/.jdgenest-lock.sha256)" = "$(sha256sum composer.lock | cut -d " " -f 1)"'
        if ($LASTEXITCODE) { throw 'Vendor DEV absent ou différent du verrouillage : exécuter composer install avant activation.' }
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
                Write-Output 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.' 
            } else {
                Test-SitePermissions
                $running = @(docker @compose --profile worker --profile scheduler ps --status running --services)
                if ($LASTEXITCODE) { throw 'Services indisponibles.' }
                if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
                else { docker @compose up -d --wait --no-build --pull never site web }
                if ($LASTEXITCODE) { throw 'Application de la configuration impossible.' }
                foreach ($service in @('worker','scheduler')) {
                    if ($running -contains $service) {
                        if ($isLocal) { & "$PSScriptRoot\demarrer-taches.ps1" -Service $service }
                        else { docker @compose --profile $service up -d --no-build --pull never $service }
                        if ($LASTEXITCODE) { throw "Actualisation impossible : $service" }
                    }
                }
            }
        }
        'build' {
            throw 'La compilation est réalisée exclusivement par GitHub Actions.'
        }
        'node-start' {
            Ensure-DevTool 'node'
            docker @compose --profile tools up -d --wait --no-build --pull never node
            if ($LASTEXITCODE) { throw 'Démarrage Vite impossible.' }
        }
        'node-stop' {
            docker @compose --profile tools stop node
            if ($LASTEXITCODE) { throw 'Arrêt Vite impossible.' }
            docker @compose --profile tools run --rm --no-deps --pull never -T --entrypoint sh node -ec 'rm -f /vite/hot'
            if ($LASTEXITCODE) { throw 'Nettoyage du marqueur Vite impossible.' }
        }
        'node-restart' {
            Ensure-DevTool 'node'
            docker @compose --profile tools up -d --force-recreate --wait --no-build --pull never node
            if ($LASTEXITCODE) { throw 'Redémarrage Vite impossible.' }
        }
        'node-status' { docker @compose --profile tools ps -a node }
        'node-logs' { docker @compose --profile tools logs --tail=100 -f node }
        'node-version' { docker @compose --profile tools exec -T node node --version; if ($LASTEXITCODE) { throw 'Node indisponible.' }; docker @compose --profile tools exec -T node pnpm --version }
        'node-install' { docker @compose --profile tools exec -T node pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store }
        'node-update' { docker @compose --profile tools exec -T node pnpm update --ignore-scripts --store-dir=/pnpm/store }
        'node-outdated' { docker @compose --profile tools exec -T node pnpm outdated }
        'node-audit' { docker @compose --profile tools exec -T node pnpm audit }
        'node-shell' { docker @compose --profile tools exec node sh }
        { $_ -in 'node-rebuild','node-build','node-debug' } { throw 'Utiliser node start pour Vite ; les images et assets de distribution sont construits par GitHub.' }
        'composer-version' { Invoke-DevComposer --version }
        { $_ -in 'composer-install','composer-update' } {
            Ensure-DevTool 'composer'
            Assert-DevVendorUnused
            # Invalidate first: a failed install must never certify a partial vendor tree.
            docker @compose --profile tools run --rm --no-deps --pull never -T --entrypoint sh composer -ec 'rm -f vendor/.jdgenest-lock.sha256'
            if ($LASTEXITCODE) { throw 'Préparation du volume Composer impossible.' }
            $verb = if ($Action -eq 'composer-install') { 'install' } else { 'update' }
            docker @compose --profile tools run --rm --no-deps --pull never -T composer $verb --no-interaction --no-plugins --no-scripts --prefer-dist
            if ($LASTEXITCODE) { throw 'Installation Composer échouée ; le volume de développement reste désactivé.' }
            docker @compose --profile tools run --rm --no-deps --pull never -T --entrypoint sh composer -ec 'test -f vendor/autoload.php; sha256sum composer.lock | cut -d " " -f 1 > vendor/.jdgenest-lock.sha256'
            if ($LASTEXITCODE) { throw 'Vérification du volume Composer impossible.' }
        }
        'composer-outdated' { Invoke-DevComposer outdated --locked }
        'composer-audit' { Invoke-DevComposer audit --locked }
        'composer-shell' {
            Ensure-DevTool 'composer'
            Assert-DevVendorUnused
            docker @compose --profile tools run --rm --no-deps --pull never -T --entrypoint sh composer -ec 'rm -f vendor/.jdgenest-lock.sha256'
            if ($LASTEXITCODE) { throw 'Préparation du volume Composer impossible.' }
            docker @compose --profile tools run --rm --no-deps --pull never --entrypoint sh composer -i
        }
        'install' {
            if ($isLocal) { & "$PSScriptRoot\init.ps1" }
            else { & "$PSScriptRoot\init.ps1" $settings }
            if ($LASTEXITCODE) { throw 'Prérequis manquants ou configuration invalide.' }
            if ($isLocal) {
                # init may have just created .env; use the same settings for build and start.
                $compose = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults','--env-file','.env',
                    '-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml','-f','environnement/async.yml','-f','environnement/async-dev.yml')
                if ($env:JDGENEST_DEV_VENDOR -eq '1') { $compose += @('-f','environnement/dev-vendor.yml') }
                $secretMode = & "$PSScriptRoot/secret-mode.ps1" $(if ($resolvedConfig) { $resolvedConfig } else { '.env' })
    $compose += @('-f',"environnement/secrets-$secretMode.yml")
    if ($env:JDGENEST_MAIL_SECRET -eq '1') { $compose += @('-f',"environnement/config/mail-secret-$secretMode.yml",'-f','environnement/config/mail-secret-async.yml') }
            }
            docker @compose --profile worker --profile scheduler config --quiet
            if ($LASTEXITCODE) { throw 'Configuration Compose invalide.' }
            docker @compose pull db redis
            if ($LASTEXITCODE) { throw 'Téléchargement des images MariaDB et Redis impossible.' }
            $revision = (git rev-parse HEAD).Trim()
            if ($LASTEXITCODE) { throw 'Révision Git illisible.' }
            $published = Get-PublishedPair $revision
            foreach ($service in 'site','web') {
                docker image tag $published[$service] "jdgenest-${service}:dev"
                if ($LASTEXITCODE) { throw "Étiquetage impossible : $service" }
            }
            Test-SitePermissions
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build --pull never site web }
            if ($LASTEXITCODE) { throw 'Démarrage des services impossible.' }
            Write-Output 'Installation des services terminée. Aucune migration de base de données n''a été exécutée.'
        }
        'start' {
            if ($isLocal) { & "$PSScriptRoot\init.ps1" }
            else { & "$PSScriptRoot\init.ps1" $settings }
            if ($LASTEXITCODE) { throw 'Invalid prerequisites.' }
            Test-SitePermissions
            if ($isLocal) { & "$PSScriptRoot\demarrer.ps1" }
            else { docker @compose up -d --wait --no-build --pull never site web }
            if ($LASTEXITCODE) { throw 'Démarrage des services impossible.' }
        }
        { $_ -in 'update','rollback' } {
            if ($Action -eq 'update') {
                if ($Mode -notin 'default','check') { throw 'Les options de compilation locale ne sont plus disponibles.' }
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
                if ($LASTEXITCODE) { throw 'Configuration ou scripts modifiés : intégrer les changements avant update.' }
                $upstreamRevision = (git rev-parse '@{upstream}').Trim()
                if ($LASTEXITCODE) { throw 'Révision distante illisible.' }
                $null = Get-PublishedPair $upstreamRevision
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
                if ($Mode -ne 'default') { throw 'Les options de compilation locale ne sont plus disponibles.' }
                $revision = (git rev-parse HEAD).Trim()
                if ($LASTEXITCODE) { throw 'Révision Git illisible.' }
                $published = Get-PublishedPair $revision
                foreach ($service in 'site','web') {
                    docker image tag $published[$service] "jdgenest-${service}:dev-candidate"
                    if ($LASTEXITCODE) { throw "Étiquetage candidat impossible : $service" }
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
                $container = docker @compose ps -a -q $service
                if ($LASTEXITCODE) { throw "Conteneur illisible : $service" }
                if ($container) {
                    $previous[$service] = docker inspect --format '{{.Image}}' $container
                } else {
                    $previous[$service] = docker image inspect --format '{{.Id}}' "jdgenest-${service}:dev"
                }
                if ($LASTEXITCODE -or !$previous[$service]) { throw "Image initiale absente : utiliser install." }
            }
            if ($Action -eq 'update' -and ($previous.site -ne $next.site -or $previous.web -ne $next.web)) {
                foreach ($service in 'site','web') {
                    docker image tag $previous[$service] "jdgenest-${service}:dev-previous"
                    if ($LASTEXITCODE) { throw "Sauvegarde impossible : $service" }
                }
            }
            function Activate-LocalPair($pair) {
                foreach ($service in 'site','web') {
                    docker image tag $pair[$service] "jdgenest-${service}:dev"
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
                docker @compose exec -T site sh /usr/local/bin/site-start php /srv/site/health.php
                if ($LASTEXITCODE) { throw 'Contrôle Laravel échoué.' }
                docker @compose exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
                if ($LASTEXITCODE) { throw 'Contrôle Nginx échoué.' }
            }
            try { Activate-LocalPair $next }
            catch {
                $failure = $_
                try { Activate-LocalPair $previous }
                catch { throw "Reprise en échec : $_. Intervention nécessaire." }
                throw "Activation en échec : $failure. Images initiales réactivées ; Git et données non restaurés."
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
            } else { docker @compose restart @services }
        }
        'status' { docker @compose --profile worker --profile scheduler ps }
        'logs' { docker @compose --profile worker --profile scheduler logs --tail=100 }
        { $_ -in 'worker','scheduler' } {
            if ($isLocal) { & "$PSScriptRoot\demarrer-taches.ps1" -Service $Action }
            else { docker @compose --profile $Action up -d --no-build --pull never $Action }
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
