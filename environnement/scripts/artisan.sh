#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
task_windows=0
windows_local=0
if [[ ${1:-} == --windows-dev ]]; then
    task_windows=1
    if [[ ${2:-} != --env-file && -z ${JDGENEST_ENV_FILE:-} ]]; then windows_local=1; fi
    shift
fi
if [[ -n ${JDGENEST_ENV_FILE:-} && ${1:-} != --env-file ]]; then
    set -- --env-file "$JDGENEST_ENV_FILE" "$@"
fi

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

if (( task_windows )); then settings=${settings//\\//}; fi
[[ -f "$settings" || $windows_local == 1 ]] || {
    echo 'Fichier de configuration introuvable.' >&2
    exit 1
}

if [[ -f $settings ]]; then settings="$(cd -- "$(dirname -- "$settings")" && pwd)/$(basename -- "$settings")"; fi
profile_settings=$settings
if [[ ! -f $profile_settings && $windows_local == 1 ]]; then profile_settings="$root/environnement/config/dev.defaults"; fi

cd "$root"

# Lire la configuration sans exécuter le fichier.
read_env() {
    sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*([^#]*).*/\1/p" "$profile_settings" |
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
if [[ $windows_local == 1 && $mode != dev ]]; then
    echo 'Le profil Windows local est réservé au développement ; indiquer une configuration explicite.' >&2
    exit 64
fi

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
if (( task_windows )); then
    command -v cygpath >/dev/null 2>&1 || { echo 'Git Bash et cygpath sont requis.' >&2; exit 1; }
    export MSYS_NO_PATHCONV=1
    compose=(docker compose --project-directory "$(cygpath -w "$root")")
    if (( windows_local )); then
        compose+=(--env-file "$(cygpath -w "$root/environnement/config/dev.defaults")")
        if [[ -f $settings ]]; then compose+=(--env-file "$(cygpath -w "$settings")"); fi
        compose+=(-p jdgenest-dev)
    else
        compose+=(--env-file "$(cygpath -w "$settings")")
    fi
    compose+=(-f "$(cygpath -w "$root/docker-compose.yml")" -f "$(cygpath -w "$override")")
else
    compose=(docker compose --project-directory "$root" --env-file "$settings" -f "$root/docker-compose.yml" -f "$override")
fi

if [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]]; then
    [[ $mode == dev ]] || { echo 'JDGENEST_DEV_VENDOR est réservé au développement.' >&2; exit 64; }
    if (( task_windows )); then compose+=(-f "$(cygpath -w "$root/environnement/dev-vendor.yml")"); else compose+=(-f "$root/environnement/dev-vendor.yml"); fi
fi

# Gestion des secrets
if [[ -f $settings ]]; then source "$root/environnement/scripts/secret-mode.sh"; else secret_mode=file; fi

secret_file="$root/environnement/secrets-$secret_mode.yml"
if (( task_windows )); then secret_file=$(cygpath -w "$secret_file"); fi
compose+=(-f "$secret_file")

# Secret SMTP facultatif
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
    mail_file="$root/environnement/config/mail-secret-$secret_mode.yml"
    if (( task_windows )); then mail_file=$(cygpath -w "$mail_file"); fi
    compose+=(-f "$mail_file")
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
    if command -v sha256sum >/dev/null 2>&1; then
        expected_lock=$(sha256sum "$root/code/composer.lock" | cut -d ' ' -f 1)
    elif command -v shasum >/dev/null 2>&1; then
        expected_lock=$(shasum -a 256 "$root/code/composer.lock" | cut -d ' ' -f 1)
    else
        echo 'Un outil SHA-256 est requis pour vérifier vendor.' >&2; exit 1
    fi
    actual_lock=$("${compose[@]}" exec -T site sh -c 'test -r /srv/site/vendor/autoload.php && cat /srv/site/vendor/.jdgenest-lock.sha256') || {
        echo 'Vendor de développement non initialisé : utiliser composer install.' >&2; exit 1;
    }
    [[ $actual_lock == "$expected_lock" ]] || { echo 'Vendor et composer.lock divergent : utiliser composer install.' >&2; exit 1; }
fi

# Terminal interactif ou automatisation
tty_args=()
[[ -t 0 && -t 1 ]] || tty_args=(-T)

if (( task_windows )); then
    php='$r=base64_decode($argv[2],true);if($r===false||!function_exists("pcntl_exec")||($r!==""&&substr($r,-1)!=="\0")){fwrite(STDERR,"Cannot forward Artisan arguments.\n");exit(127);}$a=$r===""?[]:explode("\0",$r);if($r!==""){array_pop($a);}array_unshift($a,"/srv/site/artisan");pcntl_exec(PHP_BINARY,$a);fwrite(STDERR,"Cannot execute Artisan.\n");exit(127);'
    code=$(printf '%s' "$php" | base64 | tr -d '\r\n')
    payload=$(if (( $# )); then printf '%s\0' "$@"; fi | base64 | tr -d '\r\n')
    exec "${compose[@]}" exec "${tty_args[@]}" --user www-data --workdir /srv/site site \
        sh /usr/local/bin/site-start php -r 'eval(base64_decode($argv[1]));' "$code" "$payload"
fi
exec "${compose[@]}" exec "${tty_args[@]}" --user www-data --workdir /srv/site site sh /usr/local/bin/site-start php artisan "$@"
