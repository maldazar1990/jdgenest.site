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
        update:|update:--check|update:--assets|update:--composer|update:--full|rollback:--confirm-compatible) ;;
        *) echo 'Usage : update [--check|--assets|--composer|--full] ou rollback --confirm-compatible' >&2; exit 64 ;;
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
            printf '%s\n' 'DEV : node {start|stop|restart|debug|status|rebuild|version|install|update|outdated|build|audit|shell|logs}' \
                'DEV : composer {version|install|update|outdated|audit|shell}' \
                'Alias : node-install, composer-install, etc.'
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
if [[ $action == rollback && $option != --confirm-compatible ]]; then
    echo 'Le rollback nécessite --confirm-compatible.' >&2
    exit 64
fi
printf 'Environnement : %s\n' "$mode" >&2
site_services=(site web)
site_build_services=(site web)
if [[ $mode == dev ]]; then
    site_services+=(node)
    site_build_services+=(node composer)
fi
case "$action" in
    node-*|composer-*)
        if [[ $mode != dev ]]; then echo 'Commande réservée au développement.' >&2; exit 64; fi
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
composer_tool() {
    "${compose[@]}" run --rm --no-deps -T composer "$@"
}
permission_preflight() {
    # Runs with the service's user and mounts, without touching existing files.
    "${compose[@]}" run --rm -T --no-deps --pull never --entrypoint sh site /usr/local/bin/check-site-permissions
    "${compose[@]}" run --rm -T --no-deps --pull never --entrypoint sh web /docker-entrypoint.d/40-check-permissions.sh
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
        if [[ $mode == dev ]]; then
            "${compose[@]}" exec -T node node --version
            "${compose[@]}" exec -T node pnpm --version
            "${compose[@]}" exec -T node node -e "fetch('http://127.0.0.1:5173/@vite/client').then(r=>{if(!r.ok)process.exit(1)}).catch(()=>process.exit(1))"
            composer_tool --version
        fi
        echo 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.' 
        ;;
    apply)
        bash "$root/environnement/scripts/init.sh" --non-interactive "$settings"
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        permission_preflight
        running="$("${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps --status running --services)"
        "${compose[@]}" up -d --wait --no-build "${site_services[@]}"
        for service in worker scheduler; do
            if grep -qx "$service" <<< "$running"; then
                "${compose[@]}" "${async[@]}" --profile "$service" up -d --no-build "$service"
            fi
        done
        ;;
    build)
        "${compose[@]}" build "${site_build_services[@]}"
        ;;
    install)
        bash "$root/environnement/scripts/init.sh" --non-interactive "$settings"
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        source "$root/environnement/scripts/release.sh"
        release_config
        if [[ -n $registry ]]; then
            release_main
            if [[ $mode == dev ]]; then "${compose[@]}" build node composer; fi
        else
            "${compose[@]}" build "${site_build_services[@]}"
        fi
        permission_preflight
        "${compose[@]}" up -d --wait --no-build "${site_services[@]}"
        printf '%s\n' 'Installation des services terminée.' 'Aucune migration de base de données n’a été exécutée.'
        ;;
    start)
        bash "$root/environnement/scripts/init.sh" --non-interactive "$settings"
        permission_preflight
        "${compose[@]}" up -d --wait --no-build "${site_services[@]}"
        ;;
    update|rollback)
        source "$root/environnement/scripts/release.sh"
        release_main
        if [[ $mode == dev && $action == update && $option != --check ]]; then
            "${compose[@]}" build node composer
            "${compose[@]}" up -d --wait --no-build node
        fi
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
        "${compose[@]}" "${async[@]}" --profile worker up -d --no-build worker
        ;;
    scheduler)
        "${compose[@]}" "${async[@]}" --profile scheduler up -d --no-build scheduler
        ;;
    stop-worker)
        "${compose[@]}" "${async[@]}" --profile worker stop worker
        ;;
    stop-scheduler)
        "${compose[@]}" "${async[@]}" --profile scheduler stop scheduler
        ;;
    node-start)
        "${compose[@]}" up -d --wait --no-build node
        ;;
    node-stop)
        "${compose[@]}" stop node
        ;;
    node-restart)
        "${compose[@]}" stop node
        "${compose[@]}" up -d --wait --no-build node
        ;;
    node-debug)
        "${compose[@]}" stop node
        printf '%s\n' 'Vite en mode debug (Ctrl+C pour quitter, puis node start pour revenir au mode normal).' >&2
        "${compose[@]}" run --rm --service-ports --no-deps node sh -ec 'for dir in /src /src/public /src/node_modules /pnpm/store; do [ -d $dir ] && [ -w $dir ] && [ -x $dir ] || { echo Node-permission-insuffisante:$dir >&2; exit 1; }; done; rm -f public/hot; pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store; exec pnpm dev --host 0.0.0.0 --strictPort --debug'
        ;;
    node-status)
        "${compose[@]}" ps -a node
        ;;
    node-rebuild)
        "${compose[@]}" up -d --build --force-recreate --wait node
        ;;
    node-version) "${compose[@]}" exec -T node node --version; "${compose[@]}" exec -T node pnpm --version ;;
    node-install) "${compose[@]}" exec -T node pnpm install --frozen-lockfile --ignore-scripts --store-dir=/pnpm/store ;;
    node-update) "${compose[@]}" exec -T node pnpm update --ignore-scripts --store-dir=/pnpm/store ;;
    node-outdated) "${compose[@]}" exec -T node pnpm outdated ;;
    node-build) "${compose[@]}" exec -T node pnpm build ;;
    node-audit) "${compose[@]}" exec -T node pnpm audit ;;
    node-shell) "${compose[@]}" exec node sh ;;
    node-logs) "${compose[@]}" logs --tail=100 -f node ;;
    composer-version) composer_tool --version ;;
    composer-install) composer_tool install --no-interaction --no-plugins --no-scripts --prefer-dist ;;
    composer-update) composer_tool update --no-interaction --no-plugins --no-scripts --prefer-dist ;;
    composer-outdated) composer_tool outdated --locked ;;
    composer-audit) composer_tool audit --locked ;;
    composer-shell) "${compose[@]}" run --rm --no-deps --entrypoint sh composer -i ;;
    *) echo "Commande inconnue : $action" >&2; exit 64 ;;
esac
