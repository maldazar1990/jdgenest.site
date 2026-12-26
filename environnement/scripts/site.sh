#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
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
    if (( $# < 2 || $# > 3 )); then echo 'Usage : jdgenest node|composer ACTION [CONFIG]' >&2; exit 64; fi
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
if [[ -f "$1" ]]; then
    settings_arg="$1"
    action="$2"
else
    action="$1"
    settings_arg="$2"
fi
if [[ ! -f "$settings_arg" ]]; then echo 'Fichier de paramètres introuvable.' >&2; exit 64; fi
settings="$(cd -- "$(dirname -- "$settings_arg")" && pwd)/$(basename -- "$settings_arg")"
cd "$root"
# Lire les deux alias sans exécuter le fichier .env.
read_env() {
    sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*([^#]*).*/\1/p" "$settings" |
        tail -n 1 | tr -d "\"'\r" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | tr '[:upper:]' '[:lower:]'
}
normalize_env() {
    case "$1" in
        local|dev|development) printf dev ;;
        production|prod) printf prod ;;
        '') printf '' ;;
        *) echo 'SITE_ENV ou APP_ENV invalide.' >&2; return 64 ;;
    esac
}
site_mode=$(normalize_env "$(read_env SITE_ENV)")
app_mode=$(normalize_env "$(read_env APP_ENV)")
if [[ -n $site_mode && -n $app_mode && $site_mode != "$app_mode" ]]; then
    echo 'SITE_ENV et APP_ENV contradictoires.' >&2; exit 64
fi
mode=${site_mode:-$app_mode}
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
if [[ -z $mode ]]; then echo 'SITE_ENV ou APP_ENV requis.' >&2; exit 64; fi
override="$root/environnement/$mode.yml"
if [[ ! -f "$override" ]]; then echo "Configuration Docker introuvable : $override" >&2; exit 64; fi
export JDGENEST_ENV="$mode"
case "$mode" in
    dev) export SITE_ENV=local ;;
    prod) export SITE_ENV=production ;;
esac
export APP_ENV="$SITE_ENV"
compose=(
    docker compose
    --project-directory "$root"
    --env-file "$settings"
    -f docker-compose.yml
    -f "$override"
)
source "$root/environnement/scripts/secret-mode.sh"
compose+=(-f "$root/environnement/secrets-$secret_mode.yml")
async=(-f environnement/async.yml)
if [[ "$mode" == dev ]]; then
    async+=(-f environnement/async-dev.yml)
fi
# Secrets de messagerie
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
    compose+=(-f environnement/config/mail-secret-$secret_mode.yml)
    async+=(-f environnement/config/mail-secret-async.yml)
fi
if [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]]; then
    [[ $mode == dev ]] || { echo 'JDGENEST_DEV_VENDOR est réservé au développement.' >&2; exit 64; }
    # The overlay also extends the background services defined by async files.
    compose+=("${async[@]}" -f environnement/dev-vendor.yml)
    async=()
elif [[ ${JDGENEST_DEV_VENDOR:-0} != 0 ]]; then
    echo 'JDGENEST_DEV_VENDOR doit valoir 0 ou 1.' >&2; exit 64
fi
if [[ $action == rollback && $option != --confirm-compatible ]]; then
    echo 'Le rollback nécessite --confirm-compatible.' >&2
    exit 64
fi
printf 'Environnement : %s\n' "$mode" >&2
site_services=(site web)
case "$action" in
    node-*|composer-*)
        [[ $mode == dev ]] || { echo 'Commande réservée au développement.' >&2; exit 64; }
        ;;
esac
case "$action" in
    doctor|apply|install|start|restart|rollback|worker|scheduler|node-start|node-restart|node-debug|node-rebuild)
        source "$root/environnement/scripts/data-mount.sh"
        check_data_mount "$settings"
        ;;
    update)
        if [[ $option != --check ]]; then
            source "$root/environnement/scripts/data-mount.sh"
            check_data_mount "$settings"
        fi
        ;;
esac
permission_preflight() {
    check_dev_vendor
    # Runs with the service's user and mounts, without touching existing files.
    "${compose[@]}" run --rm -T --no-deps --pull never --entrypoint sh site /usr/local/bin/check-site-permissions
    "${compose[@]}" run --rm -T --no-deps --pull never --entrypoint sh web /docker-entrypoint.d/40-check-permissions.sh
}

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
    local project volume users volumes
    project=$("${compose[@]}" config | sed -n 's/^name: //p')
    [[ $project =~ ^[a-z0-9][a-z0-9_-]*$ ]] || { echo 'Projet Compose invalide.' >&2; return 1; }
    volumes=$(docker volume ls -q --filter "label=com.docker.compose.project=$project" --filter 'label=com.docker.compose.volume=dev_vendor') || return 1
    while IFS= read -r volume; do
        [[ -n $volume ]] || continue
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

case "$action" in
    config)
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        ;;
    doctor)
        bash "$root/environnement/scripts/init.sh" --check-only "$settings"
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        "${compose[@]}" ps
        "${compose[@]}" exec -T site sh /usr/local/bin/site-start php /srv/site/health.php
        "${compose[@]}" exec -T web sh /docker-entrypoint.d/40-check-permissions.sh
        "${compose[@]}" exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
        echo 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.' 
        ;;
    apply)
        bash "$root/environnement/scripts/init.sh" --non-interactive "$settings"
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
    build)
        echo 'La compilation locale est désactivée ; publier les images sur GitHub.' >&2
        exit 64
        ;;
    install)
        bash "$root/environnement/scripts/init.sh" --non-interactive "$settings"
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        source "$root/environnement/scripts/release.sh"
        release_main
        "${compose[@]}" pull db redis
        permission_preflight
        "${compose[@]}" up -d --wait --no-build --pull never "${site_services[@]}"
        printf '%s\n' 'Installation des services terminée.' 'Aucune migration de base de données n’a été exécutée.'
        ;;
    start)
        bash "$root/environnement/scripts/init.sh" --non-interactive "$settings"
        permission_preflight
        "${compose[@]}" up -d --wait --no-build --pull never "${site_services[@]}"
        ;;
    update|rollback)
        if [[ $option != --check ]]; then check_dev_vendor; fi
        source "$root/environnement/scripts/release.sh"
        release_main
        ;;
    stop)
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler stop
        ;;
    restart)
        "${compose[@]}" restart "${site_services[@]}"
        ;;
    status)
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps
        ;;
    logs)
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler logs --tail=100
        ;;
    worker)
        check_dev_vendor
        "${compose[@]}" "${async[@]}" --profile worker up -d --no-build --pull never worker
        ;;
    scheduler)
        check_dev_vendor
        "${compose[@]}" "${async[@]}" --profile scheduler up -d --no-build --pull never scheduler
        ;;
    stop-worker)
        "${compose[@]}" "${async[@]}" --profile worker stop worker
        ;;
    stop-scheduler)
        "${compose[@]}" "${async[@]}" --profile scheduler stop scheduler
        ;;
    node-start) "${compose[@]}" --profile tools up -d --wait --no-build --pull never --no-deps node ;;
    node-stop) "${compose[@]}" --profile tools stop node; "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh node -ec 'rm -f /vite/hot' ;;
    node-restart) "${compose[@]}" --profile tools stop node; "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh node -ec 'rm -f /vite/hot'; "${compose[@]}" --profile tools up -d --wait --no-build --pull never --no-deps node ;;
    node-debug) "${compose[@]}" --profile tools stop node; "${compose[@]}" --profile tools run --rm --service-ports --no-deps --pull never --entrypoint sh node -ec 'pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store; exec pnpm dev --host 0.0.0.0 --strictPort --debug' ;;
    node-status) "${compose[@]}" --profile tools ps -a node ;;
    node-version) "${compose[@]}" --profile tools run --rm -T --no-deps --pull never --entrypoint sh node -ec 'node --version; pnpm --version' ;;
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
