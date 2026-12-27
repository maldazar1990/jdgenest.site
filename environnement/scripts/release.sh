#!/usr/bin/env bash
# Sourced by site.sh with the same Compose files and environment as start.
fail_release() { echo "$*" >&2; exit 1; }

release_config() {
    local options
    options=$("${compose[@]}" config --environment | grep -E '^(SITE_ENV|JDGENEST_GHCR|JDGENEST_BACKUP_DIR|RELEASE)=')
    registry=$(sed -n 's/^JDGENEST_GHCR=//p' <<< "$options")
    backups=$(sed -n 's/^JDGENEST_BACKUP_DIR=//p' <<< "$options")
    environment=$(sed -n 's/^SITE_ENV=//p' <<< "$options")
    environment=${environment:-production}
    release=$(sed -n 's/^RELEASE=//p' <<< "$options")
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
        ref="$registry-$target:$tag"
        docker pull --platform "$platform" "$ref" || fail_release "Téléchargement impossible pour $target à la révision $revision."
        actual=$(docker image inspect --format '{{.Os}}/{{.Architecture}} {{index .Config.Labels "org.opencontainers.image.revision"}}' "$ref")
        [[ $actual == "$platform $revision" ]] || fail_release "Image $target incompatible avec la plateforme ou la révision."
        docker image inspect --format '{{.Id}}' "$ref" > "$work/$target"
    done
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

release_main() {
    umask 077
    local gitdir state current_site current_web next_site next_web id
    gitdir=$(git rev-parse --absolute-git-dir)
    work="$gitdir/jdgenest-release.lockdir"
    mkdir -- "$work" || fail_release 'Opération en cours ou verrou résiduel dans le dossier Git.'
    trap 'rm -rf -- "${work:?}/context"; rm -f -- "$work/site" "$work/web" "$work/node" "$work/composer" "$work/pair"; rmdir -- "$work"' EXIT
    if [[ $action == update ]]; then sync_revision; fi
    release_config
    check_image_owners
    "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
    bash "$root/environnement/scripts/init.sh" --check-only "$settings"
    state="$gitdir/jdgenest-$project"
    if [[ $action == install ]]; then
        [[ -n $registry ]] || fail_release 'Configurer JDGENEST_GHCR pour télécharger les images publiées.'
        revision=$(git rev-parse HEAD)
        pull_pair
        if [[ $environment == local || $environment == dev || $environment == development ]]; then pull_dev_tools; fi
        tag_pair "$(<"$work/site")" "$(<"$work/web")"
        if [[ $environment == local || $environment == dev || $environment == development ]]; then tag_dev_tools; fi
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
    else
        [[ -n $registry ]] || fail_release 'Configurer JDGENEST_GHCR pour télécharger les images publiées.'
        [[ -z $option ]] || fail_release 'La compilation locale est désactivée ; publier les images sur GitHub.'
        pull_pair
        if [[ $environment == local || $environment == dev || $environment == development ]]; then pull_dev_tools; fi
        next_site=$(<"$work/site")
        next_web=$(<"$work/web")
    fi
    for id in "$next_site" "$next_web"; do
        [[ $id =~ ^sha256:[a-f0-9]{64}$ ]] || fail_release 'Identifiant image invalide.'
        docker image inspect --format '{{.Id}}' "$id" >/dev/null
    done
    if [[ $next_site == "$current_site" && $next_web == "$current_web" ]]; then
        if [[ $action == update && ( $environment == local || $environment == dev || $environment == development ) ]]; then tag_dev_tools; fi
        if [[ $action == update ]]; then git merge --ff-only "$revision"; fi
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
    if ! activate_pair "$next_site" "$next_web" ||
        { [[ $action == update ]] && ! git merge --ff-only "$revision"; }; then
        echo 'Activation en échec. Tentative de reprise des images initiales.' >&2
        activate_pair "$current_site" "$current_web" || fail_release 'Reprise en échec. Intervention requise.'
        fail_release 'Images initiales réactivées. Vérifier les données et les tâches.'
    fi
    if [[ $action == update && ( $environment == local || $environment == dev || $environment == development ) ]]; then tag_dev_tools; fi
    echo 'Images activées et contrôles réussis. Aucune migration exécutée.'
}
