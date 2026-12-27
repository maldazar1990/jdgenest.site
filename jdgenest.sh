
#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ $# -eq 0 ]]; then
    set -- help
fi

# A session default is equivalent to an explicit file; explicit arguments win.
if [[ -n ${JDGENEST_ENV_FILE:-} ]]; then
    case "$1" in
        artisan|backup|restore)
            if [[ ${2:-} != --env-file ]]; then set -- "$1" --env-file "$JDGENEST_ENV_FILE" "${@:2}"; fi ;;
        permissions)
            if [[ $# -eq 2 && $2 == fix ]]; then set -- "$@" --env-file "$JDGENEST_ENV_FILE"; fi ;;
        migrate-legacy)
            if [[ $# -eq 5 && ${2:-} != --env-file ]]; then set -- "$1" --env-file "$JDGENEST_ENV_FILE" "${@:2}"; fi ;;
        init)
            if [[ $# -eq 1 ]] ||
               { [[ $# -eq 2 ]] && [[ $2 == --fresh || $2 == --migration || $2 == --check || $2 == --check-only || $2 == --secrets || $2 == --manual || $2 == --from-env || $2 == --non-interactive ]]; } ||
               { [[ $# -eq 3 && $2 == --from-dir ]]; }; then set -- "$@" "$JDGENEST_ENV_FILE"; fi ;;
        update|rollback)
            if [[ $# -eq 1 ]] || [[ $# -eq 2 && $2 == --* ]]; then set -- "$@" "$JDGENEST_ENV_FILE"; fi ;;
        node|composer)
            if [[ $# -eq 2 ]]; then set -- "$@" "$JDGENEST_ENV_FILE"; fi ;;
        *) if [[ $# -eq 1 ]]; then set -- "$@" "$JDGENEST_ENV_FILE"; fi ;;
    esac
fi

if [[ ${1:-} == permissions ]]; then
    [[ ${2:-} == fix ]] || { echo 'Usage : jdgenest permissions fix [--env-file FICHIER]' >&2; exit 64; }
    shift 2
    settings="$root/.env"
    if [[ ${1:-} == --env-file && $# -eq 2 ]]; then settings=$2; shift 2; fi
    [[ $# -eq 0 ]] || { echo 'Usage : jdgenest permissions fix [--env-file FICHIER]' >&2; exit 64; }
    exec bash "$root/environnement/scripts/permissions.sh" "$settings"
fi

# Migration de l'ancienne installation
if [[ ${1:-} == migrate-legacy ]]; then
    shift
    settings="$root/.env"

    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || exit 64
        settings="$2"
        shift 2
    fi

    exec bash "$root/environnement/scripts/migrate-legacy.sh" "$settings" "$@"
fi

# Sauvegarde et restauration
if [[ ${1:-} == backup || ${1:-} == restore ]]; then
    action="$1"
    shift
    settings="$root/.env"

    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || exit 64
        settings="$2"
        shift 2
    fi

    scope=--all

    case ${1:-} in
        --db|--files|--all)
            scope="$1"
            shift
            ;;
    esac

    [[ $# -eq 1 && $1 != --* ]] || {
        echo 'Usage : jdgenest backup|restore [--env-file FICHIER] [--db|--files|--all] DOSSIER' >&2
        exit 64
    }

    script=backup.sh
    [[ $action != restore ]] || script=restore-isolated.sh

    exec bash "$root/environnement/scripts/$script" "$scope" "$settings" "$1"
fi

# Commandes Artisan
if [[ ${1:-} == artisan ]]; then
    shift
    exec bash "$root/environnement/scripts/artisan.sh" "$@"
fi

# Initialisation
if [[ ${1:-} == init ]]; then
    shift
    exec bash "$root/environnement/scripts/init.sh" "$@"
fi

# Installation initiale
if [[ $# -eq 1 && $1 == install && ! -f "$root/.env" ]]; then
    bash "$root/environnement/scripts/init.sh" --non-interactive
fi

# Configuration locale par défaut
if [[ $# -eq 1 && $1 != help && $1 != --help && $1 != -h && -f "$root/.env" ]]; then
    exec bash "$root/environnement/scripts/site.sh" "$1" "$root/.env"
fi

# Autres commandes
exec bash "$root/environnement/scripts/site.sh" "$@"
