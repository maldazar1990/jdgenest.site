#!/usr/bin/env bash
set -euo pipefail
umask 077
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
scripts="$root/environnement/scripts"
mode=auto
windows=0
interactive=0
source_dir=
[[ -t 0 && -t 1 ]] && interactive=1
if [[ ${1:-} == --windows && ( $OSTYPE == msys* || $OSTYPE == cygwin* ) ]]; then windows=1; shift; fi
case ${1:-} in
    -h|--help) cat "$root/environnement/docs/init.txt"; exit 0 ;;
    --import-laravel)
        [[ $# == 2 && -f $2 ]] || { echo 'Usage : jdgenest init --import-laravel FICHIER' >&2; exit 64; }
        exec bash "$scripts/import-laravel-env.sh" "$2" "$root/.env.example" "$root/.env" ;;
    --from-dir)
        [[ $# -ge 2 && -d $2 ]] || { echo 'Indiquer le dossier source des secrets.' >&2; exit 64; }
        source_dir=$(cd -- "$2" && pwd); mode=from-dir; shift 2 ;;
    --fresh|--migration|--check|--check-only|--secrets|--manual|--from-env|--non-interactive)
        mode=${1#--}; shift ;;
    -*) echo 'Option inconnue. Voir jdgenest init --help.' >&2; exit 64 ;;
esac
if (( $# > 1 )) || [[ ${1:-} == -* ]]; then echo 'Voir jdgenest init --help.' >&2; exit 64; fi
[[ -z ${CI:-} ]] || interactive=0
if (( ! interactive )); then
    case $mode in
        secrets|manual) echo 'Terminal interactif requis.' >&2; exit 1 ;;
        auto) mode=non-interactive ;;
    esac
fi
readonly_mode=0
case $mode in check|check-only|migration) readonly_mode=1 ;; esac
if (( $# )); then
    windows=0
    [[ ! -L $1 ]] || { echo 'Lien de configuration refusé.' >&2; exit 1; }
    [[ -f $1 ]] || { echo 'Configuration introuvable.' >&2; exit 1; }
    settings="$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")"
else
    settings="$root/.env"
    [[ ! -L $settings ]] || { echo 'Lien .env refusé.' >&2; exit 1; }
    if [[ ! -f $settings ]]; then
        (( ! readonly_mode )) || { echo '.env absent. Lancer jdgenest init.' >&2; exit 1; }
        (set -C; cat "$root/.env.example" > "$settings")
        if (( ! windows )) && ! grep -Eq '^SECRET_MODE=env$' "$settings"; then
            printf '\nSECRET_DIR=${HOME}/.jdgenest-secrets\n' >> "$settings"
        fi
        echo '.env créé. Adapter SITE_URL et SECRET_DIR avant installation.'
    fi
    if [[ $mode == auto || $mode == secrets || $mode == non-interactive ]]; then
        [[ ! -L $settings ]] || { echo 'Lien .env refusé.' >&2; exit 1; }
        added=0
        for key in SECRET_APP_KEY SECRET_DB_PASSWORD SECRET_DB_ROOT SECRET_REDIS_PASSWORD SECRET_MAIL_PASSWORD; do
            if ! grep -Eq "^[[:space:]]*(export[[:space:]]+)?$key[[:space:]]*=" "$settings"; then
                if (( ! added )); then printf '\n# Secrets Docker facultatifs\n' >> "$settings"; added=1; fi
                printf "%s=''\n" "$key" >> "$settings"
            fi
        done
    fi
fi
[[ ! -L $settings ]] || { echo 'Lien .env refusé.' >&2; exit 1; }
# Read environment names without executing dotenv.
read_env_name() {
    local value
    value=$(sed -nE "s/^[[:space:]]*(export[[:space:]]+)?$1[[:space:]]*=[[:space:]]*([^#]*).*/\2/p" "$settings" | tr -d "\"'\r" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    case "$value" in
        '') return 0 ;;
        local|dev|development) echo dev ;;
        production|prod) echo prod ;;
        *) echo "Valeur $1 invalide ou dupliquée." >&2; return 1 ;;
    esac
}
site_mode=$(read_env_name SITE_ENV)
app_mode=$(read_env_name APP_ENV)
if [[ -n $site_mode && -n $app_mode && $site_mode != "$app_mode" ]]; then
    echo 'SITE_ENV et APP_ENV incompatibles.' >&2; exit 1
fi
profile=${site_mode:-$app_mode}
[[ -n $profile ]] || { echo 'SITE_ENV ou APP_ENV requis.' >&2; exit 1; }
if [[ $profile == prod ]]; then windows=0; export SITE_ENV=production APP_ENV=production; else export SITE_ENV=local APP_ENV=local; fi
export JDGENEST_ENV="$profile"
cd "$root"
docker compose version >/dev/null || { echo 'Docker Compose indisponible.' >&2; exit 1; }
[[ $(docker info --format '{{.OSType}}' 2>/dev/null) == linux ]] || { echo 'Moteur Docker Linux inaccessible.' >&2; exit 1; }
compose=(docker compose --project-directory "$root")
if (( windows )); then compose+=(--env-file "$root/environnement/config/dev.defaults" -p jdgenest-dev); fi
compose+=(--env-file "$settings" -f "$root/docker-compose.yml")
compose+=(-f "$root/environnement/$profile.yml")
source "$scripts/secret-mode.sh"
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then compose+=(-f "$root/environnement/config/mail-secret-$secret_mode.yml"); fi
compose+=(-f "$root/environnement/secrets-$secret_mode.yml")
# Keep Compose values out of diagnostics, including malformed dotenv lines.
if ! resolved=$("${compose[@]}" config 2>/dev/null); then
    echo 'Configuration invalide. Vérifier SECRET_DIR, RELEASE et la syntaxe du fichier. Voir jdgenest init --help.' >&2
    exit 1
fi
if [[ $secret_mode == env ]]; then
    case $mode in fresh|manual|from-dir|secrets) echo 'Mode env : renseigner les secrets existants dans .env.' >&2; exit 1 ;; esac
    # Validate effective Compose interpolation without printing values.
    effective=$("${compose[@]}" config --environment 2>/dev/null) || exit 1
    required=(SECRET_APP_KEY SECRET_DB_PASSWORD SECRET_DB_ROOT SECRET_REDIS_PASSWORD)
    if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then required+=(SECRET_MAIL_PASSWORD); fi
    for key in "${required[@]}"; do
        value=$(printf '%s\n' "$effective" | sed -n "s/^$key=//p")
        [[ -n $value ]] || { echo "Secret manquant : $key" >&2; exit 1; }
        case $key in
          SECRET_APP_KEY) [[ $value =~ ^base64:[A-Za-z0-9+/]{43}=$ ]] || { echo 'SECRET_APP_KEY invalide.' >&2; exit 1; } ;;
          SECRET_REDIS_PASSWORD) [[ $value =~ ^[a-fA-F0-9]+$ ]] || { echo 'SECRET_REDIS_PASSWORD doit être hexadécimal.' >&2; exit 1; } ;;
        esac
    done
    echo 'Secrets .env vérifiés.'
    exit 0
fi
windows=0
project=$(sed -n 's/^name: //p' <<< "$resolved")
secret_file=$(awk '/^secrets:/{s=1} s && /^  db_password:/{d=1} d && /^    file: /{sub(/^    file: /,""); print; exit}' <<< "$resolved")
[[ $secret_file == */db_password || $secret_file == *\\db_password ]] || { echo 'Chemin db_password non résolu.' >&2; exit 1; }
secret_dir=${secret_file%?db_password}
if command -v cygpath >/dev/null; then secret_dir=$(cygpath -u "$secret_dir"); fi
[[ $secret_dir == /* && $secret_dir != / && ! -L $secret_dir ]] || { echo 'SECRET_DIR invalide.' >&2; exit 1; }
files=(db_password db_root redis_password)
key_dir=$secret_dir
if (( windows )); then
    key_dir=$(cygpath -u "$LOCALAPPDATA/JDGenestLocal/docker-dev")
    files+=(app_key.dpapi)
else
    files+=(app_key)
fi
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then files+=(mail_password); fi
[[ ! -L $key_dir ]] || { echo 'Lien vers le dossier de clés refusé.' >&2; exit 1; }
source "$scripts/secrets-menu.sh"
run_init
