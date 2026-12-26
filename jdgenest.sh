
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
    settings="$root/.env"

    # Configuration explicite
    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || {
            echo 'Usage : jdgenest artisan --env-file FICHIER [arguments Artisan]' >&2
            exit 64
        }

        settings="$2"
        shift 2
    fi

    [[ -f "$settings" ]] || {
        echo 'Fichier de configuration introuvable.' >&2
        exit 1
    }

    settings="$(cd -- "$(dirname -- "$settings")" && pwd)/$(basename -- "$settings")"

    cd "$root"

    # Lire la configuration sans exécuter le fichier.
    read_env() {
        sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*([^#]*).*/\1/p" "$settings" |
            tail -n 1 |
            tr -d "\"'\r" |
            sed 's/^[[:space:]]*//;s/[[:space:]]*$//' |
            tr '[:upper:]' '[:lower:]'
    }

    normalize_env() {
        case "$1" in
            local|dev|development) printf dev ;;
            production|prod) printf prod ;;
            '') printf '' ;;
            *)
                echo 'SITE_ENV ou APP_ENV invalide.' >&2
                return 64
                ;;
        esac
    }

    site_mode=$(normalize_env "$(read_env SITE_ENV)")
    app_mode=$(normalize_env "$(read_env APP_ENV)")

    if [[ -n $site_mode && -n $app_mode && $site_mode != "$app_mode" ]]; then
        echo 'SITE_ENV et APP_ENV contradictoires.' >&2
        exit 64
    fi

    mode=${site_mode:-$app_mode}

    [[ -n "$mode" ]] || {
        echo 'SITE_ENV ou APP_ENV requis.' >&2
        exit 64
    }

    override="$root/environnement/$mode.yml"

    [[ -f "$override" ]] || {
        echo "Configuration Docker introuvable : $override" >&2
        exit 64
    }

    export JDGENEST_ENV="$mode"

    case "$mode" in
        dev) export SITE_ENV=local ;;
        prod) export SITE_ENV=production ;;
    esac

    export APP_ENV="$SITE_ENV"

    # Configuration Docker Compose
    compose=(
        docker compose
        --project-directory "$root"
        --env-file "$settings"
        -f "$root/docker-compose.yml"
        -f "$override"
    )

    if [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]]; then
        [[ $mode == dev ]] || { echo 'JDGENEST_DEV_VENDOR est réservé au développement.' >&2; exit 64; }
        compose+=(-f "$root/environnement/dev-vendor.yml")
    fi

    # Gestion des secrets
    source "$root/environnement/scripts/secret-mode.sh"

    compose+=(
        -f "$root/environnement/secrets-$secret_mode.yml"
    )

    # Secret SMTP facultatif
    if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
        compose+=(
            -f "$root/environnement/config/mail-secret-$secret_mode.yml"
        )
    fi

    # Do not run against a stale container after changing the selected config.
    hash_line=$("${compose[@]}" config --hash site)
    [[ $hash_line =~ ^site[[:space:]]([a-f0-9]{64})$ ]] || { echo 'Empreinte Compose du site illisible.' >&2; exit 1; }
    expected_hash=${BASH_REMATCH[1]}
    container_id=$("${compose[@]}" ps -q site)
    [[ $container_id =~ ^[a-f0-9]{12,64}$ ]] || { echo 'Un conteneur site actif unique est requis.' >&2; exit 1; }
    actual_hash=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.config-hash"}}' "$container_id")
    [[ $actual_hash == "$expected_hash" ]] || { echo 'La configuration du site actif diffère du fichier sélectionné. Vérifier la cible et appliquer la configuration avant Artisan.' >&2; exit 1; }

    if [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]]; then
        expected_lock=$(sha256sum "$root/code/composer.lock" | cut -d ' ' -f 1)
        actual_lock=$("${compose[@]}" exec -T site sh -c 'test -r /srv/site/vendor/autoload.php && cat /srv/site/vendor/.jdgenest-lock.sha256') || {
            echo 'Vendor de développement non initialisé : utiliser composer install.' >&2; exit 1;
        }
        [[ $actual_lock == "$expected_lock" ]] || { echo 'Vendor et composer.lock divergent : utiliser composer install.' >&2; exit 1; }
    fi

    # Terminal interactif ou automatisation
    tty_args=()
    [[ -t 0 && -t 1 ]] || tty_args=(-T)

    exec "${compose[@]}" exec "${tty_args[@]}" --user www-data --workdir /srv/site site \
        sh /usr/local/bin/site-start php artisan "$@"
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
