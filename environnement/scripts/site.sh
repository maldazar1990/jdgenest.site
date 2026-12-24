#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"

# Aide
if [[ ${1:-} == help || ${1:-} == --help || ${1:-} == -h ]]; then
    cat "$root/environnement/docs/aide.txt"
    exit 0
fi

option=

# Options de mise à jour et de rollback
if [[ ${1:-} == update || ${1:-} == rollback ]]; then
    action=$1
    shift

    if [[ ${1:-} == --* ]]; then
        option=$1
        shift
    fi

    case "$action:$option" in
        update:|update:--check|update:--assets|update:--composer|update:--full|rollback:--confirm-compatible)
            ;;
        *)
            echo 'Usage : update [--check|--assets|--composer|--full] ou rollback --confirm-compatible' >&2
            exit 64
            ;;
    esac

    if (( $# > 1 )); then
        exit 64
    fi

    set -- "$action" "${1:-$root/.env}"
fi

# Utiliser automatiquement le fichier .env
if [[ $# -eq 1 ]]; then
    set -- "$1" "$root/.env"
fi

if [[ $# -ne 2 ]]; then
    echo "Usage : jdgenest ACTION" >&2
    exit 64
fi

# Compatibilité avec le lanceur existant
if [[ -f "$1" ]]; then
    settings_arg="$1"
    action="$2"
else
    action="$1"
    settings_arg="$2"
fi

if [[ ! -f "$settings_arg" ]]; then
    echo "Fichier de paramètres introuvable." >&2
    exit 64
fi

settings="$(cd -- "$(dirname -- "$settings_arg")" && pwd)/$(basename -- "$settings_arg")"

cd "$root"

# Lire APP_ENV sans exécuter le fichier .env
app_env="$(
    sed -nE \
        's/^[[:space:]]*APP_ENV[[:space:]]*=[[:space:]]*([^#]*).*/\1/p' \
        "$settings" |
    tail -n 1 |
    tr -d "\"'\r" |
    sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
)"

# Sélectionner la configuration Docker
case "$app_env" in
    local|dev|development)
        mode=dev
        ;;
    production|prod)
        mode=prod
        ;;
    *)
        echo "APP_ENV invalide ou absent : $app_env" >&2
        exit 64
        ;;
esac

override="$root/environnement/$mode.yml"

if [[ ! -f "$override" ]]; then
    echo "Configuration Docker introuvable : $override" >&2
    exit 64
fi

export JDGENEST_ENV="$mode"

compose=(
    docker compose
    --project-directory "$root"
    --env-file "$settings"
    -f docker-compose.yml
    -f "$override"
)

async=(-f environnement/async.yml)

# Secrets de messagerie
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
    compose+=(-f environnement/config/mail-secret.yml)
    async+=(-f environnement/config/mail-secret-async.yml)
fi

# Protection du rollback
if [[ $action == rollback && $option != --confirm-compatible ]]; then
    echo "Le rollback nécessite --confirm-compatible." >&2
    exit 64
fi

printf 'Environnement : %s\n' "$mode" >&2

case "$action" in

    config)
        "${compose[@]}" "${async[@]}" \
            --profile worker \
            --profile scheduler \
            config --quiet
        ;;

    doctor)
        bash "$root/environnement/scripts/init.sh" \
            --check-only "$settings"

        "${compose[@]}" "${async[@]}" \
            --profile worker \
            --profile scheduler \
            config --quiet

        "${compose[@]}" ps

        "${compose[@]}" exec -T site \
            sh /usr/local/bin/site-start \
            php /srv/site/health.php

        "${compose[@]}" exec -T web \
            wget -qO /dev/null \
            http://127.0.0.1:8080/fpm-ping

        echo 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.'
        ;;

    apply)
        bash "$root/environnement/scripts/init.sh" \
            --non-interactive "$settings"

        "${compose[@]}" "${async[@]}" \
            --profile worker \
            --profile scheduler \
            config --quiet

        running="$(
            "${compose[@]}" "${async[@]}" \
                --profile worker \
                --profile scheduler \
                ps --status running --services
        )"

        "${compose[@]}" up -d --wait --no-build site web

        for service in worker scheduler; do
            if grep -qx "$service" <<< "$running"; then
                "${compose[@]}" "${async[@]}" \
                    --profile "$service" \
                    up -d --no-build "$service"
            fi
        done
        ;;

    build)
        "${compose[@]}" build site web
        ;;

    install)
        bash "$root/environnement/scripts/init.sh" \
            --non-interactive "$settings"

        "${compose[@]}" "${async[@]}" \
            --profile worker \
            --profile scheduler \
            config --quiet

        source "$root/environnement/scripts/release.sh"

        release_config

        if [[ -n $registry ]]; then
            release_main
        else
            "${compose[@]}" build site web
        fi

        "${compose[@]}" up -d --wait --no-build site web

        printf '%s\n' \
            'Installation des services terminée.' \
            'Aucune migration de base de données n’a été exécutée.'
        ;;

    start)
        bash "$root/environnement/scripts/init.sh" \
            --non-interactive "$settings"

        "${compose[@]}" up -d --wait --no-build site web
        ;;

    update|rollback)
        source "$root/environnement/scripts/release.sh"
        release_main
        ;;

    stop)
        "${compose[@]}" "${async[@]}" \
            --profile worker \
            --profile scheduler \
            stop
        ;;

    restart)
        "${compose[@]}" restart site web
        ;;

    status)
        "${compose[@]}" "${async[@]}" \
            --profile worker \
            --profile scheduler \
            ps
        ;;

    logs)
        "${compose[@]}" "${async[@]}" \
            --profile worker \
            --profile scheduler \
            logs --tail=100
        ;;

    worker)
        "${compose[@]}" "${async[@]}" \
            --profile worker \
            up -d --no-build worker
        ;;

    scheduler)
        "${compose[@]}" "${async[@]}" \
            --profile scheduler \
            up -d --no-build scheduler
        ;;

    stop-worker)
        "${compose[@]}" "${async[@]}" \
            --profile worker \
            stop worker
        ;;

    stop-scheduler)
        "${compose[@]}" "${async[@]}" \
            --profile scheduler \
            stop scheduler
        ;;

    *)
        echo "Commande inconnue : $action" >&2
        exit 64
        ;;

esac