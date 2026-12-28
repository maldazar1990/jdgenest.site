#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
task_windows=0
windows_dev=0
profile_settings=
if [[ ${1:-} == --windows-dev ]]; then
    task_windows=1
    shift
    case ${1:-} in
        node|composer) if [[ $# -le 2 && -z ${JDGENEST_ENV_FILE:-} ]]; then windows_dev=1; fi ;;
        doctor|install|start|apply|restart|worker|scheduler|clean) if [[ $# -eq 1 && -z ${JDGENEST_ENV_FILE:-} ]]; then windows_dev=1; fi ;;
        update|rollback) if [[ -z ${JDGENEST_ENV_FILE:-} && ( $# -eq 1 || ( $# -eq 2 && ${2:-} == --* ) ) ]]; then windows_dev=1; fi ;;
        *) echo 'Action indisponible par ce chemin Windows.' >&2; exit 64 ;;
    esac
fi
# Conserver l'initialisation initiale si aucun fichier n'a été sélectionné.
if [[ ${1:-} == install && $# -eq 1 && -z ${JDGENEST_ENV_FILE:-} && ! -f "$root/.env" ]]; then
    if [[ $task_windows == 1 ]]; then
        [[ -z ${DOCKER_HOST:-} && $(docker context show) == desktop-linux ]] || { echo 'Docker Desktop local requis.' >&2; exit 1; }
        bash "$root/environnement/scripts/init.sh" --windows --non-interactive
    else bash "$root/environnement/scripts/init.sh" --non-interactive; fi
fi
# Le fichier explicite reste prioritaire sur le défaut de session.
if [[ -n ${JDGENEST_ENV_FILE:-} ]]; then
    case ${1:-} in
        node|composer) if [[ $# -eq 2 ]]; then set -- "$@" "$JDGENEST_ENV_FILE"; fi ;;
        update|rollback) if [[ $# -eq 1 || ( $# -eq 2 && ${2:-} == --* ) ]]; then set -- "$@" "$JDGENEST_ENV_FILE"; fi ;;
        *) if [[ $# -eq 1 ]]; then set -- "$@" "$JDGENEST_ENV_FILE"; fi ;;
    esac
fi
# L'aide reste disponible sans .env, mais les outils DEV restent masqués.
if [[ ${1:-} == help || ${1:-} == --help || ${1:-} == -h ]]; then
    set -- help "${2:-$root/.env}"
    if [[ ! -f "$2" ]]; then
        cat "$root/environnement/docs/aide.txt"
        exit 0
    fi
fi
# Accepter les commandes imbriquées et leurs alias plats.
if [[ ${1:-} == node || ${1:-} == composer ]]; then
    if (( $# < 2 || $# > 3 )); then echo 'Usage : task node|composer -- ACTION [CONFIG]' >&2; exit 64; fi
    tool=$1
    sub=$2
    shift 2
    set -- "$tool-$sub" "$@"
fi
option=
if [[ ${1:-} == update || ${1:-} == rollback ]]; then
    action=$1
    shift
    if [[ ${1:-} == --* ]]; then
        option=$1
        shift
    fi
    case "$action:$option" in
        update:|update:--check|rollback:--confirm-compatible) ;;
        *) echo 'Usage : update [--check] ou rollback --confirm-compatible ; la compilation est effectuée sur GitHub.' >&2; exit 64 ;;
    esac
    if (( $# > 1 )); then exit 64; fi
    set -- "$action" "${1:-$root/.env}"
fi
if [[ $# -eq 1 ]]; then set -- "$1" "$root/.env"; fi
if [[ $# -ne 2 ]]; then echo 'Usage : jdgenest ACTION' >&2; exit 64; fi
if [[ $task_windows == 1 ]]; then set -- "$1" "${2//\\//}"; fi
action=$1
settings_arg=$2
if [[ ! -f "$settings_arg" ]]; then
    if [[ $task_windows == 1 && $windows_dev == 1 && $settings_arg == "$root/.env" ]]; then
        settings="$root/.env"
        profile_settings="$root/environnement/config/dev.defaults"
    else
        echo 'Fichier de paramètres introuvable.' >&2; exit 64
    fi
else
    settings="$(cd -- "$(dirname -- "$settings_arg")" && pwd)/$(basename -- "$settings_arg")"
fi
cd "$root"
source "$root/environnement/scripts/compose-context.sh"
load_compose_profile
if [[ $action == clean ]]; then
    [[ $mode == prod ]] || { echo 'Nettoyage réservé au profil de production.' >&2; exit 64; }
    [[ ! -e $root/release.manifest && ! -L $root/release.manifest ]] || { echo 'Nettoyage indisponible dans un kit de production.' >&2; exit 64; }
    [[ $(git rev-parse --is-inside-work-tree) == true && -z $(git rev-parse --show-cdup) ]] || { echo 'Racine Git inattendue.' >&2; exit 1; }
    gitdir=$(git rev-parse --absolute-git-dir)
    work="$gitdir/jdgenest-release.lockdir"
    mkdir -- "$work" || { echo 'Opération en cours ou verrou résiduel.' >&2; exit 1; }
    trap 'rmdir -- "$work"' EXIT
    git diff --quiet && git diff --cached --quiet || { echo 'Modifications suivies détectées ; nettoyage annulé.' >&2; exit 1; }
    source "$root/environnement/scripts/release.sh"
    clean_production_checkout || { echo 'Nettoyage du checkout incomplet.' >&2; exit 1; }
    echo 'Nettoyage du checkout terminé.'
    exit 0
fi
if [[ $action == help ]]; then
    cat "$root/environnement/docs/aide.txt"
    if [[ $mode == dev ]]; then
        if [[ -f "$root/environnement/docs/aide-dev.txt" ]]; then
            cat "$root/environnement/docs/aide-dev.txt"
        else
            printf '%s\n' 'DEV : images et assets publiés sur GitHub Actions ; utiliser update après publication.'
        fi
    fi
    exit 0
fi
configure_site_compose
if [[ $action == rollback && $option != --confirm-compatible ]]; then
    echo 'Le rollback nécessite --confirm-compatible.' >&2
    exit 64
fi
printf 'Environnement : %s\n' "$mode" >&2
site_services=(site web)
case "$action" in
    node-*|composer-*)
        [[ $mode == dev ]] || { echo 'Commande réservée au développement.' >&2; exit 64; }
        [[ $task_windows == 0 || $windows_dev == 1 ]] || { echo 'Commande réservée au développement local.' >&2; exit 64; }
        ;;
esac
if [[ $task_windows == 1 && $windows_dev == 1 ]]; then
    [[ -z ${DOCKER_HOST:-} && $(docker context show) == desktop-linux ]] || { echo 'Docker Desktop local requis.' >&2; exit 1; }
fi
case "$action" in
    doctor|apply|install|start|restart|rollback|worker|scheduler|node-start|node-restart|node-debug|node-rebuild)
        source "$root/environnement/scripts/storage-common.sh"
        if [[ $task_windows == 1 ]]; then check_windows_data_mount "${profile_settings:-$settings}"; else check_data_mount "$settings"; fi
        ;;
    update)
        if [[ $option != --check ]]; then
            source "$root/environnement/scripts/storage-common.sh"
            if [[ $task_windows == 1 ]]; then check_windows_data_mount "${profile_settings:-$settings}"; else check_data_mount "$settings"; fi
        fi
        ;;
esac
permission_preflight() {
    check_dev_vendor
    # Runs with the service's user and mounts, without touching existing files.
    "${compose[@]}" run --rm -T --no-deps --pull never --entrypoint sh site /usr/local/bin/check-site-permissions
    "${compose[@]}" run --rm -T --no-deps --pull never --entrypoint sh web /docker-entrypoint.d/40-check-permissions.sh
}

run_init() {
    local init_mode=$1
    if [[ $task_windows == 1 && $windows_dev == 1 ]]; then
        bash "$root/environnement/scripts/init.sh" --windows "$init_mode"
    elif [[ $task_windows == 1 ]]; then
        # init.sh invokes Docker with POSIX paths and needs Git Bash conversion.
        env -u MSYS_NO_PATHCONV bash "$root/environnement/scripts/init.sh" "$init_mode" "$settings"
    else
        bash "$root/environnement/scripts/init.sh" "$init_mode" "$settings"
    fi
}

ensure_windows_dev_tool() (
    local target=$1 remote owner repository
    [[ $(git branch --show-current) == dev ]] || { echo 'La branche locale dev est requise pour les images de développement.' >&2; exit 1; }
    revision=$(git rev-parse HEAD)
    [[ $revision =~ ^[0-9a-f]{40}$ ]] || { echo 'Révision Git invalide.' >&2; exit 1; }
    registry=$("${compose[@]}" config --environment | sed -n 's/^JDGENEST_GHCR=//p' | tail -n 1)
    if [[ -z $registry ]]; then
        remote=$(git remote get-url origin)
        if [[ $remote =~ ^https://github[.]com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)$ || $remote =~ ^git@github[.]com:([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)$ ]]; then
            owner=${BASH_REMATCH[1],,}
            repository=${BASH_REMATCH[2]%.git}
            registry="ghcr.io/$owner/${repository,,}"
        else
            echo 'Configurer JDGENEST_GHCR ou un remote origin GitHub.' >&2; exit 1
        fi
    fi
    [[ $registry =~ ^ghcr[.]io/[a-z0-9_.-]+/[a-z0-9_.-]+$ ]] || { echo 'Préfixe GHCR invalide.' >&2; exit 1; }
    work=$(mktemp -d)
    trap 'rm -f -- "$work/node" "$work/composer"; rmdir -- "$work"' EXIT
    source "$root/environnement/scripts/release.sh"
    pull_dev_tool "$target"
    docker image tag "$(<"$work/$target")" "jdgenest-$target:dev"
)

check_dev_vendor() {
    [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]] || return 0
    "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh composer -ec '
        test -s vendor/autoload.php && test -f vendor/.jdgenest-lock.sha256 &&
        test "$(sha256sum composer.lock | cut -d " " -f 1)" = "$(cat vendor/.jdgenest-lock.sha256)" || {
            echo "Vendor absent ou verrouillage modifié : exécuter composer install avant activation." >&2; exit 1;
        }
    '
}

composer_tool() {
    "${compose[@]}" --profile tools run --rm -T --no-deps --pull never composer "$@"
}

check_vendor_idle() {
    local project volume users volumes count=0
    project=$("${compose[@]}" config | sed -n 's/^name: //p')
    [[ $project =~ ^[a-z0-9][a-z0-9_-]*$ ]] || { echo 'Projet Compose invalide.' >&2; return 1; }
    volumes=$(docker volume ls -q --filter "label=com.docker.compose.project=$project" --filter 'label=com.docker.compose.volume=dev_vendor') || return 1
    while IFS= read -r volume; do
        [[ -n $volume ]] || continue
        ((count+=1))
        [[ $task_windows == 0 || $count -le 1 ]] || { echo 'Plusieurs volumes vendor DEV identifiés.' >&2; return 1; }
        users=$(docker ps -q --filter "volume=$volume") || return 1
        [[ -z $users ]] || { echo 'Le volume vendor DEV est utilisé : arrêter les services qui le montent avant Composer.' >&2; return 1; }
    done <<< "$volumes"
}

composer_sync() {
    local action=$1
    check_vendor_idle
    "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh composer -ec '
        printf "%s\n" dirty > vendor/.jdgenest-lock.sha256
        composer "$1" --no-interaction --no-plugins --no-scripts --prefer-dist
        sha256sum composer.lock | cut -d " " -f 1 > vendor/.jdgenest-lock.sha256
    ' sh "$action"
}

if [[ $task_windows == 1 && $windows_dev == 1 ]]; then
    case "$action" in
        node-start|node-restart) ensure_windows_dev_tool node ;;
        composer-version|composer-install|composer-update|composer-outdated|composer-audit|composer-shell) ensure_windows_dev_tool composer ;;
        node-debug|node-rebuild|node-build) echo 'Les images et assets de distribution sont construits par GitHub.' >&2; exit 64 ;;
    esac
fi

case "$action" in
    doctor)
        run_init --check-only
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        "${compose[@]}" ps
        "${compose[@]}" exec -T site sh /usr/local/bin/site-start php /srv/site/health.php
        "${compose[@]}" exec -T web sh /docker-entrypoint.d/40-check-permissions.sh
        "${compose[@]}" exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
        echo 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.' 
        ;;
    apply)
        run_init --non-interactive
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        permission_preflight
        running="$("${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps --status running --services)"
        "${compose[@]}" up -d --wait --no-build --pull never "${site_services[@]}"
        for service in worker scheduler; do
            if grep -qx "$service" <<< "$running"; then
                "${compose[@]}" "${async[@]}" --profile "$service" up -d --no-build --pull never "$service"
            fi
        done
        ;;
    install)
        run_init --non-interactive
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        source "$root/environnement/scripts/release.sh"
        release_main
        "${compose[@]}" pull db redis
        permission_preflight
        "${compose[@]}" up -d --wait --no-build --pull never "${site_services[@]}"
        printf '%s\n' 'Installation des services terminée.' 'Aucune migration de base de données n’a été exécutée.'
        ;;
    start)
        run_init --non-interactive
        permission_preflight
        "${compose[@]}" up -d --wait --no-build --pull never "${site_services[@]}"
        ;;
    update|rollback)
        if [[ $option != --check ]]; then check_dev_vendor; fi
        source "$root/environnement/scripts/release.sh"
        release_main
        ;;
    restart)
        check_dev_vendor
        "${compose[@]}" restart "${site_services[@]}"
        ;;
    worker|scheduler)
        check_dev_vendor
        if [[ $task_windows == 1 && $windows_dev == 1 ]]; then
            "${compose[@]}" "${async[@]}" --profile "$action" up -d --no-build --pull never --no-deps "$action"
        else "${compose[@]}" "${async[@]}" --profile "$action" up -d --no-build --pull never "$action"; fi
        ;;
    node-start)
        if [[ $task_windows == 1 ]]; then "${compose[@]}" --profile tools up -d --wait --no-build --pull never node
        else "${compose[@]}" --profile tools up -d --wait --no-build --pull never --no-deps node; fi ;;
    node-stop) "${compose[@]}" --profile tools stop node; "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh node -ec 'rm -f /vite/hot' ;;
    node-restart)
        if [[ $task_windows == 1 ]]; then "${compose[@]}" --profile tools up -d --force-recreate --wait --no-build --pull never node
        else "${compose[@]}" --profile tools stop node; "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh node -ec 'rm -f /vite/hot'; "${compose[@]}" --profile tools up -d --wait --no-build --pull never --no-deps node; fi ;;
    node-debug) "${compose[@]}" --profile tools stop node; "${compose[@]}" --profile tools run --rm --service-ports --no-deps --pull never --entrypoint sh node -ec 'pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store; exec pnpm dev --host 0.0.0.0 --strictPort --debug' ;;
    node-status) "${compose[@]}" --profile tools ps -a node ;;
    node-version)
        if [[ $task_windows == 1 ]]; then "${compose[@]}" --profile tools exec -T node node --version; "${compose[@]}" --profile tools exec -T node pnpm --version
        else "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh node -ec 'node --version; pnpm --version'; fi ;;
    node-install) "${compose[@]}" --profile tools exec -T node pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store ;;
    node-update) "${compose[@]}" --profile tools exec -T node pnpm update --ignore-scripts --store-dir=/pnpm/store ;;
    node-outdated) "${compose[@]}" --profile tools exec -T node pnpm outdated ;;
    node-audit) "${compose[@]}" --profile tools exec -T node pnpm audit ;;
    node-shell) "${compose[@]}" --profile tools exec node sh ;;
    node-logs) "${compose[@]}" --profile tools logs --tail=100 -f node ;;
    composer-version) composer_tool --version ;;
    composer-install) composer_sync install ;;
    composer-update) composer_sync update ;;
    composer-outdated) composer_tool outdated --locked ;;
    composer-audit) composer_tool audit --locked ;;
    composer-shell) check_vendor_idle; "${compose[@]}" --profile tools run --rm --no-deps --pull never --entrypoint sh composer -ec 'printf "%s\n" dirty > vendor/.jdgenest-lock.sha256; exec sh -i' ;;
    *) echo "Commande inconnue : $action" >&2; exit 64 ;;
esac
