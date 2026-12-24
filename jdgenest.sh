#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ $# -eq 0 ]]; then exec bash "$root/environnement/scripts/site.sh" help; fi
if [[ ${1:-} == migrate-legacy ]]; then
    shift
    settings="$root/.env"
    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || exit 64
        settings="$2"; shift 2
    fi
    exec bash "$root/environnement/scripts/migrate-legacy.sh" "$settings" "$@"
fi
if [[ ${1:-} == backup || ${1:-} == restore ]]; then
    action="$1"; shift
    settings="$root/.env"
    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || exit 64
        settings="$2"; shift 2
    fi
    scope=--all
    case ${1:-} in --db|--files|--all) scope="$1"; shift ;; esac
    [[ $# -eq 1 && $1 != --* ]] || { echo 'Usage : jdgenest backup|restore [--env-file FICHIER] [--db|--files|--all] DOSSIER' >&2; exit 64; }
    script=backup.sh
    [[ $action != restore ]] || script=restore-isolated.sh
    exec bash "$root/environnement/scripts/$script" "$scope" "$settings" "$1"
fi
if [[ ${1:-} == artisan ]]; then
    shift
    settings="$root/.env"
    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || { echo 'Usage : jdgenest artisan --env-file FICHIER [arguments Artisan]' >&2; exit 64; }
        settings="$2"
        shift 2
    fi
    [[ -f "$settings" ]] || { echo 'Fichier de configuration introuvable.' >&2; exit 1; }
    settings="$(cd -- "$(dirname -- "$settings")" && pwd)/$(basename -- "$settings")"
    tty_args=()
    [[ -t 0 && -t 1 ]] || tty_args=(-T)
    cd "$root"
    exec docker compose --project-directory "$root" --env-file "$settings" -f "$root/docker-compose.yml" exec "${tty_args[@]}" site sh /usr/local/bin/site-start php artisan "$@"
fi
if [[ ${1:-} == init ]]; then
    shift
    exec bash "$root/environnement/scripts/init.sh" "$@"
fi
if [[ $# -eq 1 && $1 == install && ! -f "$root/.env" ]]; then
    bash "$root/environnement/scripts/init.sh" --non-interactive
fi
if [[ $# -eq 1 && $1 != help && $1 != --help && $1 != -h && -f "$root/.env" ]]; then
    exec bash "$root/environnement/scripts/site.sh" "$1" "$root/.env"
fi
exec bash "$root/environnement/scripts/site.sh" "$@"
