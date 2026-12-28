#!/usr/bin/env bash
# Sourced by site.sh with the same Compose files and environment as start.
fail_release() { echo "$*" >&2; exit 1; }

release_config() {
    local options
    options=$("${compose[@]}" config --environment | grep -E '^(SITE_ENV|JDGENEST_GHCR|JDGENEST_BACKUP_DIR|JDGENEST_STATE_DIR|COMPOSE_PROJECT_NAME|RELEASE)=')
    registry=$(sed -n 's/^JDGENEST_GHCR=//p' <<< "$options")
    backups=$(sed -n 's/^JDGENEST_BACKUP_DIR=//p' <<< "$options")
    environment=$(sed -n 's/^SITE_ENV=//p' <<< "$options")
    environment=${environment:-production}
    release=$(sed -n 's/^RELEASE=//p' <<< "$options")
    state_dir=$(sed -n 's/^JDGENEST_STATE_DIR=//p' <<< "$options")
    explicit_project=$(sed -n 's/^COMPOSE_PROJECT_NAME=//p' <<< "$options")
    # Compose returns env-file paths verbatim. Git Bash needs POSIX paths for
    # filesystem checks, including paths supplied in Windows drive notation.
    if [[ ${task_windows:-0} == 1 ]]; then
        case $state_dir in
            [A-Za-z]:[/\\]*) state_dir=$(cygpath -u "$state_dir") || fail_release 'Chemin d’état Windows invalide.' ;;
        esac
        case $backups in
            [A-Za-z]:[/\\]*) backups=$(cygpath -u "$backups") || fail_release 'Chemin de sauvegarde Windows invalide.' ;;
        esac
    fi
    project=$("${compose[@]}" config | sed -n 's/^name: //p')
    [[ $project =~ ^[a-z0-9][a-z0-9_-]*$ && $release =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] ||
        fail_release 'Projet ou RELEASE invalide.'
    if [[ -n $registry ]]; then
        [[ $registry =~ ^ghcr[.]io/[a-z0-9_.-]+/[a-z0-9_.-]+$ ]] ||
            fail_release 'JDGENEST_GHCR attendu : ghcr.io/proprietaire/depot en minuscules.'
    fi
    if [[ $environment == production && $release == dev ]]; then
        fail_release 'Choisir un tag RELEASE distinct de dev pour la production.'
    fi
}

check_image_owners() {
    local owners ref owner
    owners=$(docker ps -a --format '{{.Image}} {{.Label "com.docker.compose.project"}}')
    while read -r ref owner; do
        if [[ $ref == "jdgenest-site:$release" || $ref == "jdgenest-web:$release" ]]; then
            [[ $owner == "$project" ]] || fail_release 'RELEASE utilisée par un autre projet. Choisir un tag distinct.'
        fi
    done <<< "$owners"
}

# Never resolve a mutable branch or latest tag on the registry.
pull_pair() {
    local target ref actual platform tag
    platform=$(docker info --format '{{.OSType}}/{{.Architecture}}') || fail_release 'Impossible de déterminer la plateforme Docker.'
    case "$platform" in
        linux/arm64|linux/aarch64) platform=linux/arm64 ;;
        linux/amd64|linux/x86_64) platform=linux/amd64 ;;
        *) fail_release "Plateforme Docker non prise en charge : $platform" ;;
    esac
    [[ $revision =~ ^[0-9a-f]{40}$ ]] || fail_release 'Révision Git invalide.'
    tag=$revision
    case "$environment" in local|dev|development) tag="dev-$revision" ;; esac
    for target in site web; do
        if [[ ${kit_mode:-0} == 1 ]]; then
            if [[ $target == site ]]; then ref="$registry-$target@$site_digest"; else ref="$registry-$target@$web_digest"; fi
        else ref="$registry-$target:$tag"; fi
        docker pull --platform "$platform" "$ref" || fail_release "Téléchargement impossible pour $target à la révision $revision."
        actual=$(docker image inspect --format '{{.Os}}/{{.Architecture}} {{index .Config.Labels "org.opencontainers.image.revision"}}' "$ref")
        [[ $actual == "$platform $revision" ]] || fail_release "Image $target incompatible avec la plateforme ou la révision."
        docker image inspect --format '{{.Id}}' "$ref" > "$work/$target"
    done
}

# The manifest is data, never a shell script. Reject unknown or duplicate keys.
read_kit_manifest() {
    local key value line count=0
    revision= site_digest= web_digest= migrations_digest=
    [[ -f $root/release.manifest && ! -L $root/release.manifest ]] || fail_release 'Manifeste du kit absent ou non fiable.'
    while IFS= read -r line || [[ -n $line ]]; do
        ((count+=1))
        [[ $line == *=* ]] || fail_release 'Manifeste du kit invalide.'
        key=${line%%=*}; value=${line#*=}
        case $key in
            REVISION) [[ -z $revision ]] || fail_release 'Révision dupliquée.'; revision=$value ;;
            SITE_DIGEST) [[ -z $site_digest ]] || fail_release 'Digest site dupliqué.'; site_digest=$value ;;
            WEB_DIGEST) [[ -z $web_digest ]] || fail_release 'Digest web dupliqué.'; web_digest=$value ;;
            MIGRATIONS_DIGEST) [[ -z $migrations_digest ]] || fail_release 'Digest des migrations dupliqué.'; migrations_digest=$value ;;
            *) fail_release 'Champ inconnu dans le manifeste.' ;;
        esac
    done < "$root/release.manifest"
    [[ $count == 4 && $revision =~ ^[0-9a-f]{40}$ && $site_digest =~ ^sha256:[0-9a-f]{64}$ && $web_digest =~ ^sha256:[0-9a-f]{64}$ && $migrations_digest =~ ^sha256:[0-9a-f]{64}$ ]] ||
        fail_release 'Révision ou digests du manifeste invalides.'
}

kit_configuration() {
    local file
    local -a digest_command
    if command -v sha256sum >/dev/null 2>&1; then
        digest_command=(sha256sum)
    elif command -v shasum >/dev/null 2>&1; then
        digest_command=(shasum -a 256)
    else
        fail_release 'sha256sum ou shasum est requis pour vérifier la configuration du kit.'
    fi
    # Restrict comparison to deployment configuration; scripts may evolve between releases.
    (
        cd "$root"
        for file in docker-compose.yml environnement/prod.yml environnement/async.yml environnement/secrets-file.yml environnement/secrets-env.yml environnement/config/mail-secret.yml environnement/config/mail-secret-file.yml environnement/config/mail-secret-env.yml environnement/config/mail-secret-async.yml environnement/config/*.defaults; do
            [[ ! -f $file ]] || "${digest_command[@]}" "$file"
        done
    ) > "$work/config"
}

# Tool images are development-only and must match the application revision.
pull_dev_tool() {
    local target=$1 ref actual platform
    [[ $target == node || $target == composer ]] || fail_release 'Outil de développement invalide.'
    [[ $revision =~ ^[0-9a-f]{40}$ ]] || fail_release 'Révision Git invalide.'
    platform=$(docker info --format '{{.OSType}}/{{.Architecture}}') || fail_release 'Plateforme Docker indisponible.'
    case "$platform" in
        linux/arm64|linux/aarch64) platform=linux/arm64 ;;
        linux/amd64|linux/x86_64) platform=linux/amd64 ;;
        *) fail_release "Plateforme Docker non prise en charge : $platform" ;;
    esac
    ref="$registry-$target:dev-$revision"
    docker pull --platform "$platform" "$ref" || fail_release "Image d'outillage indisponible : $target."
    actual=$(docker image inspect --format '{{.Os}}/{{.Architecture}} {{index .Config.Labels "org.opencontainers.image.revision"}}' "$ref")
    [[ $actual == "$platform $revision" ]] || fail_release "Image d'outillage incompatible : $target."
    docker image inspect --format '{{.Id}}' "$ref" > "$work/$target"
    [[ $(<"$work/$target") =~ ^sha256:[a-f0-9]{64}$ ]] || fail_release "Identifiant image invalide : $target."
}

pull_dev_tools() {
    pull_dev_tool node
    pull_dev_tool composer
}

tag_dev_tools() {
    docker image tag "$(<"$work/node")" jdgenest-node:dev &&
    docker image tag "$(<"$work/composer")" jdgenest-composer:dev
}

tag_pair() {
    docker image tag "$1" "jdgenest-site:$release" &&
    docker image tag "$2" "jdgenest-web:$release"
}

activate_pair() {
    local service
    tag_pair "$1" "$2" || return 1
    "${compose[@]}" up -d --wait --wait-timeout 120 --no-deps --no-build --pull never site web || return 1
    for service in worker scheduler; do
        if grep -Fxq "$service" <<< "$running"; then
            "${compose[@]}" "${async[@]}" --profile "$service" up -d --wait --wait-timeout 120 \
                --no-deps --no-build --pull never "$service" || return 1
        fi
    done
    "${compose[@]}" exec -T site sh /usr/local/bin/site-start php /srv/site/health.php &&
    "${compose[@]}" exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
}

sync_revision() {
    local changes upstream
    git symbolic-ref --quiet HEAD >/dev/null || fail_release 'Branche Git active requise.'
    changes=$(git status --porcelain --untracked-files=all)
    [[ -z $changes || $option == --check ]] || fail_release 'Modifications locales détectées. Mise à jour annulée.'
    git fetch
    upstream=$(git rev-parse --verify '@{upstream}')
    git merge-base --is-ancestor HEAD "$upstream" || fail_release 'Avance rapide impossible ou commits locaux non publiés.'
    git diff --stat HEAD "$upstream"
    git diff --name-only HEAD "$upstream" -- code/database/migrations/
    if [[ $option == --check ]]; then
        [[ -z $changes ]] || echo 'Modifications locales présentes.'
        echo "Révision distante : $upstream. Aucune activation."
        exit 0
    fi
    if [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]] && ! git diff --quiet HEAD "$upstream" -- code/composer.lock; then
        fail_release 'Le verrouillage Composer change : synchroniser le dépôt et réinstaller vendor avant activation du volume DEV.'
    fi
    git diff --quiet HEAD "$upstream" -- docker-compose.yml environnement/async.yml environnement/dev.yml environnement/prod.yml environnement/async-dev.yml 'environnement/config/*.defaults' \
        environnement/config/mail-secret*.yml environnement/secrets-*.yml ||
        fail_release 'Configuration des services modifiée. Examiner et intégrer séparément avant la bascule.'
    revision=$upstream
}

# Retire uniquement les fichiers suivis ciblés ; ne jamais utiliser git clean.
clean_production_checkout() {
    local sparse_file current
    sparse_file=$(git rev-parse --git-path info/sparse-checkout) || return 1
    current=$(git config --bool --get core.sparseCheckout || :)
    if [[ $current == true ]]; then
        [[ -f $sparse_file ]] && { cmp -s "$sparse_file" <(production_checkout_patterns) ||
            cmp -s "$sparse_file" <(production_checkout_patterns previous) ||
            cmp -s "$sparse_file" <(production_checkout_patterns legacy); } || {
            echo 'Checkout partiel personnalisé conservé ; nettoyage ignoré.' >&2
            return 1
        }
    fi
    production_checkout_patterns | git sparse-checkout set --no-cone --stdin
}

production_checkout_patterns() {
    printf '%s\n' '/*' '!/.agents/' '!/.codex/' '!/.vscode/' '!/docs/' \
        '!/AGENTS.md' '!/README.md' '!/code/.agents/' '!/code/.codex/' \
        '!/code/.vscode/' '!/code/AGENTS.md' '!/code/README.md' \
        '!/code/resources/js/' '!/code/resources/sass/'
    if [[ ${1:-} != legacy ]]; then
        printf '%s\n' '!/wiki-brouillon/' '!/.github/' '!/.env.example' '!/LIRE-MOI.txt' \
            '!/environnement/README.md' '!/code/tests/' '!/code/boost.json' \
            '!/code/package.json' '!/code/package-lock.json' '!/code/pnpm-lock.yaml' \
            '!/code/pnpm-workspace.yaml' '!/code/vite.config.js'
    fi
    if [[ ${1:-} != legacy && ${1:-} != previous ]]; then
        printf '%s\n' '!/install/'
    fi
}

release_main() {
    umask 077
    local gitdir state current_site current_web next_site next_web id current_migrations next_migrations
    kit_mode=0
    if [[ -e $root/release.manifest || -L $root/release.manifest ]]; then
        kit_mode=1
        read_kit_manifest
        release_config
        [[ $environment == production && $explicit_project == "$project" ]] ||
            fail_release 'Le kit exige SITE_ENV=production et COMPOSE_PROJECT_NAME explicite.'
        [[ $state_dir == /* && -d $state_dir && -w $state_dir && ! -L $state_dir ]] ||
            fail_release 'JDGENEST_STATE_DIR doit désigner un dossier privé absolu existant.'
        state_dir=$(cd "$state_dir" && pwd -P)
        [[ $state_dir != "$root" && $state_dir != "$root/"* ]] || fail_release 'État du kit requis hors de son répertoire.'
        gitdir=$state_dir
    else
        gitdir=$(git rev-parse --absolute-git-dir)
    fi
    work="$gitdir/jdgenest-release.lockdir"
    mkdir -- "$work" || fail_release 'Opération en cours ou verrou résiduel dans le dossier d’état.'
    trap 'rm -rf -- "${work:?}/context"; rm -f -- "$work/site" "$work/web" "$work/node" "$work/composer" "$work/pair" "$work/config" "$work/migrations" "$work/previous-migrations"; rmdir -- "$work"' EXIT
    if [[ $kit_mode == 1 ]]; then
        state="$gitdir/jdgenest-$project"
        kit_configuration
        if [[ -f $state.config ]]; then
            cmp -s "$work/config" "$state.config" || fail_release 'Configuration du kit modifiée : examiner et intégrer séparément avant activation.'
            [[ $action != install ]] || fail_release 'Ce kit est déjà installé : utiliser start ou update.'
            [[ -f $state.migrations && ! -L $state.migrations ]] || fail_release 'Empreinte initiale des migrations absente : revue manuelle requise.'
            read -r current_migrations < "$state.migrations"
            [[ $current_migrations =~ ^sha256:[0-9a-f]{64}$ ]] || fail_release 'Empreinte des migrations active invalide.'
            if [[ $action == update && $current_migrations != "$migrations_digest" ]]; then
                echo 'Attention : les migrations ont changé. Examiner leur compatibilité ; aucune migration ne sera exécutée.' >&2
            fi
        elif [[ $action != install ]]; then
            fail_release 'Configuration initiale du kit absente : installation ou reprise manuelle requise.'
        fi
        if [[ $action == update && $option == --check ]]; then
            printf 'Révision du kit : %s. Aucune activation.\n' "$revision"
            return
        fi
    else
        if [[ $action == update ]]; then sync_revision; fi
        release_config
        state="$gitdir/jdgenest-$project"
    fi
    check_image_owners
    "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
    run_init --check-only
    if [[ $action == install ]]; then
        [[ -n $registry ]] || fail_release 'Configurer JDGENEST_GHCR pour télécharger les images publiées.'
        if [[ $kit_mode == 0 ]]; then revision=$(git rev-parse HEAD); fi
        pull_pair
        if [[ $environment == local || $environment == dev || $environment == development ]]; then pull_dev_tools; fi
        tag_pair "$(<"$work/site")" "$(<"$work/web")"
        if [[ $environment == local || $environment == dev || $environment == development ]]; then tag_dev_tools; fi
        if [[ $kit_mode == 1 && ! -f $state.config ]]; then
            printf '%s\n' "$migrations_digest" > "$work/migrations"
            mv -- "$work/migrations" "$state.migrations"
            cp -- "$work/config" "$state.config"
        fi
        return
    fi
    running=$("${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps --status running --services)
    current_site=$(docker inspect --format '{{.Image}}' "$("${compose[@]}" ps -q site)")
    current_web=$(docker inspect --format '{{.Image}}' "$("${compose[@]}" ps -q web)")
    [[ $current_site =~ ^sha256:[a-f0-9]{64}$ && $current_web =~ ^sha256:[a-f0-9]{64}$ ]] ||
        fail_release 'Site et web actifs requis. Utiliser install pour une première installation.'
    if [[ $environment == production || -n $backups ]]; then
        [[ $backups == /* && -d $backups && -w $backups && ! -L $backups ]] ||
            fail_release 'JDGENEST_BACKUP_DIR doit désigner un dossier privé absolu existant.'
        backups=$(cd "$backups" && pwd -P)
        [[ $backups != "$root" && $backups != "$root/"* ]] || fail_release 'Sauvegardes hors du dépôt uniquement.'
    fi
    if [[ $action == rollback ]]; then
        [[ -f $state.previous ]] || fail_release 'Aucune paire précédente enregistrée.'
        read -r next_site next_web < "$state.previous"
        if [[ $kit_mode == 1 ]]; then
            [[ -f $state.previous-migrations && ! -L $state.previous-migrations ]] || fail_release 'Empreinte précédente des migrations absente.'
            read -r next_migrations < "$state.previous-migrations"
            [[ $next_migrations =~ ^sha256:[0-9a-f]{64}$ ]] || fail_release 'Empreinte précédente des migrations invalide.'
        fi
    else
        [[ -n $registry ]] || fail_release 'Configurer JDGENEST_GHCR pour télécharger les images publiées.'
        [[ -z $option ]] || fail_release 'La compilation locale est désactivée ; publier les images sur GitHub.'
        pull_pair
        if [[ $environment == local || $environment == dev || $environment == development ]]; then pull_dev_tools; fi
        next_site=$(<"$work/site")
        next_web=$(<"$work/web")
        if [[ $kit_mode == 1 ]]; then next_migrations=$migrations_digest; fi
    fi
    for id in "$next_site" "$next_web"; do
        [[ $id =~ ^sha256:[a-f0-9]{64}$ ]] || fail_release 'Identifiant image invalide.'
        docker image inspect --format '{{.Id}}' "$id" >/dev/null
    done
    if [[ $next_site == "$current_site" && $next_web == "$current_web" ]]; then
        if [[ $kit_mode == 1 && $next_migrations != "$current_migrations" ]]; then
            fail_release 'Images actives et empreinte des migrations incohérentes.'
        fi
        if [[ $action == update && ( $environment == local || $environment == dev || $environment == development ) ]]; then tag_dev_tools; fi
        if [[ $action == update && $kit_mode == 0 ]]; then git merge --ff-only "$revision"; fi
        if [[ $action == update && $kit_mode == 0 && $environment == production ]]; then
            clean_production_checkout || echo 'Nettoyage du checkout incomplet ; vérifier le dépôt.' >&2
        fi
        echo 'Ces images sont déjà actives.'; return
    fi
    if [[ -n $backups ]]; then
        bash "$root/environnement/scripts/backup.sh" --all "$settings" "$backups/$project-$(date -u +%Y%m%dT%H%M%SZ)-$$"
    fi
    docker image tag "$current_site" "jdgenest-site:recovery-$project"
    docker image tag "$current_web" "jdgenest-web:recovery-$project"
    # Preserve the two actual running images, including after a tag was moved.
    docker image tag "$current_site" "jdgenest-site:previous-$project"
    docker image tag "$current_web" "jdgenest-web:previous-$project"
    printf '%s %s\n' "$current_site" "$current_web" > "$work/pair"
    mv -- "$work/pair" "$state.previous"
    if [[ $kit_mode == 1 ]]; then
        printf '%s\n' "$current_migrations" > "$work/previous-migrations"
        mv -- "$work/previous-migrations" "$state.previous-migrations"
    fi
    if ! activate_pair "$next_site" "$next_web" ||
        { [[ $action == update && $kit_mode == 0 ]] && ! git merge --ff-only "$revision"; }; then
        echo 'Activation en échec. Tentative de reprise des images initiales.' >&2
        activate_pair "$current_site" "$current_web" || fail_release 'Reprise en échec. Intervention requise.'
        fail_release 'Images initiales réactivées. Vérifier les données et les tâches.'
    fi
    if [[ $kit_mode == 1 ]]; then
        printf '%s\n' "$next_migrations" > "$work/migrations"
        mv -- "$work/migrations" "$state.migrations"
    fi
    if [[ $action == update && ( $environment == local || $environment == dev || $environment == development ) ]]; then tag_dev_tools; fi
    if [[ $action == update && $kit_mode == 0 && $environment == production ]]; then
        clean_production_checkout || echo 'Nettoyage du checkout incomplet ; vérifier le dépôt.' >&2
    fi
    echo 'Images activées et contrôles réussis. Aucune migration exécutée.'
}
