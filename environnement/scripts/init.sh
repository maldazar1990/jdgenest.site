#!/usr/bin/env bash

set -euo pipefail
umask 077

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
scripts="$root/environnement/scripts"

mode=auto
windows=0
interactive=0
source_dir=

# Configuration par défaut.
default_settings="$root/.env"

if [[ -f /etc/jdgenest/site.prod.defaults ]]; then
    default_settings="/etc/jdgenest/site.prod.defaults"
fi

# Détection du terminal interactif.
[[ -t 0 && -t 1 ]] && interactive=1

# Compatibilité Windows.
if [[ ${1:-} == --windows && ( $OSTYPE == msys* || $OSTYPE == cygwin* ) ]]; then
    windows=1
    shift
fi

# Une configuration explicite reste prioritaire. L'aide et l'import Laravel
# ne prennent pas de configuration cible en argument.
if [[ -n ${JDGENEST_ENV_FILE:-} ]]; then
    selected_settings=$JDGENEST_ENV_FILE
    if (( windows )); then selected_settings=${selected_settings//\\//}; fi
    if [[ $# -eq 0 ]] ||
       { [[ $# -eq 1 ]] && [[ $1 == --fresh || $1 == --migration || $1 == --check || $1 == --check-only || $1 == --secrets || $1 == --manual || $1 == --from-env || $1 == --non-interactive ]]; } ||
       { [[ $# -eq 2 && $1 == --from-dir ]]; }; then
        set -- "$@" "$selected_settings"
    fi
fi

# Analyse des arguments.
case ${1:-} in
    -h|--help)
        cat "$root/environnement/docs/init.txt"
        exit 0
        ;;

    --import-laravel)
        [[ $# == 2 && -f $2 ]] || {
            echo 'Usage : jdgenest init --import-laravel FICHIER' >&2
            exit 64
        }

        exec bash "$scripts/import-laravel-env.sh" \
            "$2" "$root/.env.example" "$root/.env"
        ;;

    --from-dir)
        [[ $# -ge 2 && -d $2 ]] || {
            echo 'Indiquer le dossier source des secrets.' >&2
            exit 64
        }

        source_dir=$(cd -- "$2" && pwd)
        mode=from-dir
        shift 2
        ;;

    --fresh|--migration|--check|--check-only|--secrets|--manual|--from-env|--non-interactive)
        mode=${1#--}
        shift
        ;;

    -*)
        echo 'Option inconnue. Voir jdgenest init --help.' >&2
        exit 64
        ;;
esac

if (( $# > 1 )) || [[ ${1:-} == -* ]]; then
    echo 'Voir jdgenest init --help.' >&2
    exit 64
fi

# Désactiver les interactions en CI.
[[ -z ${CI:-} ]] || interactive=0

if (( ! interactive )); then
    case $mode in
        secrets|manual)
            echo 'Terminal interactif requis.' >&2
            exit 1
            ;;

        auto)
            mode=non-interactive
            ;;
    esac
fi

# Modes sans modification.
readonly_mode=0

case $mode in
    check|check-only|migration)
        readonly_mode=1
        ;;
esac
if (( readonly_mode )); then
    echo 'Les permissions effectives des volumes ne sont pas vérifiées par init --check ; elles le seront avant le démarrage avec les images construites.' >&2
fi

# Sélection du fichier de configuration.
if (( $# )); then
    windows=0

    [[ ! -L $1 ]] || {
        echo 'Lien de configuration refusé.' >&2
        exit 1
    }

    [[ -f $1 ]] || {
        echo 'Configuration introuvable.' >&2
        exit 1
    }

    settings="$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")"
else
    settings="$default_settings"

    [[ ! -L $settings ]] || {
        echo 'Lien de configuration refusé.' >&2
        exit 1
    }

    if [[ ! -f $settings ]]; then
        (( ! readonly_mode )) || {
            echo 'Configuration absente. Lancer jdgenest init.' >&2
            exit 1
        }

        (
            set -C
            cat "$root/.env.example" > "$settings"
        )

        if (( ! windows )) && ! grep -Eq '^SECRET_MODE=env$' "$settings"; then
            printf '\nSECRET_DIR=${HOME}/.jdgenest-secrets\n' >> "$settings"
        fi

        echo '.env créé. Adapter SITE_URL et SECRET_DIR avant installation.'
    fi

    # Ajouter les variables facultatives uniquement au .env local.
    if [[ $settings == "$root/.env" ]]; then
        if [[ $mode == auto || $mode == secrets || $mode == non-interactive ]]; then
            added=0

            for key in \
                SECRET_APP_KEY \
                SECRET_DB_PASSWORD \
                SECRET_DB_ROOT \
                SECRET_REDIS_PASSWORD \
                SECRET_MAIL_PASSWORD
            do
                if ! grep -Eq "^[[:space:]]*(export[[:space:]]+)?$key[[:space:]]*=" "$settings"; then
                    if (( ! added )); then
                        printf '\n# Secrets Docker facultatifs\n' >> "$settings"
                        added=1
                    fi

                    printf "%s=''\n" "$key" >> "$settings"
                fi
            done
        fi
    fi
fi

[[ ! -L $settings ]] || {
    echo 'Lien de configuration refusé.' >&2
    exit 1
}

# Lire les variables sans exécuter le fichier dotenv.
read_env_name() {
    local value

    value=$(
        sed -nE \
            "s/^[[:space:]]*(export[[:space:]]+)?$1[[:space:]]*=[[:space:]]*([^#]*).*/\2/p" \
            "$settings" |
        tr -d "\"'\r" |
        sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
    )

    case "$value" in
        '')
            return 0
            ;;

        local|dev|development)
            echo dev
            ;;

        production|prod)
            echo prod
            ;;

        *)
            echo "Valeur $1 invalide ou dupliquée." >&2
            return 1
            ;;
    esac
}

# Déterminer l'environnement.
site_mode=$(read_env_name SITE_ENV)
app_mode=$(read_env_name APP_ENV)

if [[ -n $site_mode && -n $app_mode && $site_mode != "$app_mode" ]]; then
    echo 'SITE_ENV et APP_ENV incompatibles.' >&2
    exit 1
fi

profile=${site_mode:-$app_mode}

[[ -n $profile ]] || {
    echo 'SITE_ENV ou APP_ENV requis.' >&2
    exit 1
}

case "$profile" in
    prod)
        windows=0
        export SITE_ENV=production
        export APP_ENV=production
        ;;

    dev)
        export SITE_ENV=local
        export APP_ENV=local
        ;;
esac

export JDGENEST_ENV="$profile"

cd "$root"

# Vérification de Docker.
docker compose version >/dev/null 2>&1 || {
    echo 'Docker Compose indisponible.' >&2
    exit 1
}

[[ $(docker info --format '{{.OSType}}' 2>/dev/null) == linux ]] || {
    echo 'Moteur Docker Linux inaccessible.' >&2
    exit 1
}

# Configuration Docker Compose.
compose=(
    docker compose
    --project-directory "$root"
)

if (( windows )); then
    compose+=(
        --env-file "$root/environnement/config/dev.defaults"
        -p jdgenest-dev
    )
fi

compose+=(
    --env-file "$settings"
    -f "$root/docker-compose.yml"
    -f "$root/environnement/$profile.yml"
)

# Déterminer le mode de stockage des secrets.
source "$scripts/secret-mode.sh"

if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
    compose+=(
        -f "$root/environnement/config/mail-secret-$secret_mode.yml"
    )
fi

compose+=(
    -f "$root/environnement/secrets-$secret_mode.yml"
)

# Résoudre la configuration sans afficher les valeurs sensibles.
if ! resolved=$("${compose[@]}" config 2>/dev/null); then
    echo 'Configuration invalide. Vérifier SECRET_DIR, RELEASE et la syntaxe du fichier.' >&2
    echo 'Voir jdgenest init --help.' >&2
    exit 1
fi

# ============================================================
# MODE ENV
# ============================================================

if [[ $secret_mode == env ]]; then
    case $mode in
        fresh|manual|from-dir|secrets)
            echo 'Mode env : renseigner les secrets existants dans .env.' >&2
            exit 1
            ;;
    esac

    effective=$(
        "${compose[@]}" config --environment 2>/dev/null
    ) || exit 1

    required=(
        SECRET_APP_KEY
        SECRET_DB_PASSWORD
        SECRET_DB_ROOT
        SECRET_REDIS_PASSWORD
    )

    if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
        required+=(SECRET_MAIL_PASSWORD)
    fi

    for key in "${required[@]}"; do
        value=$(
            printf '%s\n' "$effective" |
            sed -n "s/^$key=//p"
        )

        [[ -n $value ]] || {
            echo "Secret manquant : $key" >&2
            exit 1
        }

        case $key in
            SECRET_APP_KEY)
                [[ $value =~ ^base64:[A-Za-z0-9+/]{43}=$ ]] || {
                    echo 'SECRET_APP_KEY invalide.' >&2
                    exit 1
                }
                ;;

            SECRET_REDIS_PASSWORD)
                [[ $value =~ ^[a-fA-F0-9]+$ ]] || {
                    echo 'SECRET_REDIS_PASSWORD doit être hexadécimal.' >&2
                    exit 1
                }
                ;;
        esac
    done

    unset effective value

    echo 'Secrets .env vérifiés.'
    exit 0
fi

# ============================================================
# MODE FILE
# ============================================================

project=$(sed -n 's/^name: //p' <<< "$resolved")

secret_file=$(
    awk '
        /^secrets:/ {s=1}
        s && /^  db_password:/ {d=1}
        d && /^    file: / {
            sub(/^    file: /, "")
            print
            exit
        }
    ' <<< "$resolved"
)

[[ $secret_file == */db_password || $secret_file == *\\db_password ]] || {
    echo 'Chemin db_password non résolu.' >&2
    exit 1
}

secret_dir=${secret_file%?db_password}

# Conversion des chemins Windows lorsque nécessaire.
if command -v cygpath >/dev/null 2>&1; then
    secret_dir=$(cygpath -u "$secret_dir")
fi

[[ $secret_dir == /* && $secret_dir != / && ! -L $secret_dir ]] || {
    echo 'SECRET_DIR invalide.' >&2
    exit 1
}

# Secrets identiques sous Linux et Windows.
files=(
    db_password
    db_root
    redis_password
    app_key
)

key_dir="$secret_dir"

# Secret SMTP facultatif.
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
    files+=(mail_password)
fi

[[ ! -L $key_dir ]] || {
    echo 'Lien vers le dossier de clés refusé.' >&2
    exit 1
}

# Ne pas conserver la configuration résolue en mémoire inutilement.
unset resolved

# ============================================================
# INITIALISATION ET GESTION DES SECRETS
# ============================================================

source "$scripts/secrets-menu.sh"

run_init
