#!/usr/bin/env bash
# Fonctions communes aux commandes Compose. L'appelant définit root et settings.

load_compose_profile() {
    local site_mode app_mode
    read_env() {
        sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*([^#]*).*/\1/p" "${profile_settings:-$settings}" |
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
    site_mode=$(normalize_env "$(read_env SITE_ENV)") || return $?
    app_mode=$(normalize_env "$(read_env APP_ENV)") || return $?
    if [[ -n $site_mode && -n $app_mode && $site_mode != "$app_mode" ]]; then
        echo 'SITE_ENV et APP_ENV contradictoires.' >&2; return 64
    fi
    mode=${site_mode:-$app_mode}
}

configure_site_compose() {
    local override
    if [[ -z $mode ]]; then echo 'SITE_ENV ou APP_ENV requis.' >&2; return 64; fi
    override="$root/environnement/$mode.yml"
    if [[ ! -f "$override" ]]; then echo "Configuration Docker introuvable : $override" >&2; return 64; fi
    if [[ ${task_windows:-0} == 1 ]]; then
        if [[ ${windows_dev:-0} == 1 && $mode != dev ]]; then
            echo 'Le profil Windows local est réservé au développement.' >&2; return 64
        fi
        export JDGENEST_ENV="$mode"
        if [[ $mode == dev ]]; then export SITE_ENV=local; else export SITE_ENV=production; fi
        export APP_ENV="$SITE_ENV"
        export MSYS_NO_PATHCONV=1
        compose=(docker compose --project-directory .)
        if [[ ${windows_dev:-0} == 1 ]]; then
            compose+=(--env-file environnement/config/dev.defaults)
            if [[ -f $settings ]]; then compose+=(--env-file .env); fi
            compose+=(-p jdgenest-dev)
        else
            compose+=(--env-file "$(cygpath -w "$settings")")
        fi
        compose+=(-f docker-compose.yml -f "environnement/$mode.yml" -f environnement/async.yml)
        if [[ $mode == dev ]]; then compose+=(-f environnement/async-dev.yml); fi
        if [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]]; then
            [[ ${windows_dev:-0} == 1 && $mode == dev ]] || { echo 'JDGENEST_DEV_VENDOR est réservé au développement local.' >&2; return 64; }
            compose+=(-f environnement/dev-vendor.yml)
        fi
        if [[ -f $settings ]]; then source "$root/environnement/scripts/secret-mode.sh"; else secret_mode=file; fi
        compose+=(-f "environnement/secrets-$secret_mode.yml")
        if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
            compose+=(-f "environnement/config/mail-secret-$secret_mode.yml" -f environnement/config/mail-secret-async.yml)
        fi
        async=()
        return
    fi
    export JDGENEST_ENV="$mode"
    case "$mode" in
        dev) export SITE_ENV=local ;;
        prod) export SITE_ENV=production ;;
    esac
    export APP_ENV="$SITE_ENV"
    compose=(docker compose --project-directory "$root" --env-file "$settings" -f docker-compose.yml -f "$override")
    source "$root/environnement/scripts/secret-mode.sh"
    compose+=(-f "$root/environnement/secrets-$secret_mode.yml")
    async=(-f environnement/async.yml)
    if [[ "$mode" == dev ]]; then async+=(-f environnement/async-dev.yml); fi
    if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
        compose+=(-f environnement/config/mail-secret-$secret_mode.yml)
        async+=(-f environnement/config/mail-secret-async.yml)
    fi
    if [[ ${JDGENEST_DEV_VENDOR:-0} == 1 ]]; then
        [[ $mode == dev ]] || { echo 'JDGENEST_DEV_VENDOR est réservé au développement.' >&2; return 64; }
        compose+=("${async[@]}" -f environnement/dev-vendor.yml)
        async=()
    elif [[ ${JDGENEST_DEV_VENDOR:-0} != 0 ]]; then
        echo 'JDGENEST_DEV_VENDOR doit valoir 0 ou 1.' >&2; return 64
    fi
}

select_task_compose_settings() {
    if (( $# > 1 )); then echo 'Usage : task ACTION -- [FICHIER]' >&2; return 64; fi
    profile_settings=
    if [[ ${task_windows:-0} == 1 && $# == 0 && -z ${JDGENEST_ENV_FILE:-} ]]; then
        windows_dev=1
        settings="$root/.env"
        if [[ -f $settings ]]; then profile_settings=$settings; else profile_settings="$root/environnement/config/dev.defaults"; fi
        return
    fi
    windows_dev=0
    local settings_arg
    if (( $# )); then settings_arg=$1; else settings_arg=${JDGENEST_ENV_FILE:-$root/.env}; fi
    if [[ ! -f $settings_arg ]]; then echo 'Fichier de paramètres introuvable.' >&2; return 64; fi
    settings="$(cd -- "$(dirname -- "$settings_arg")" && pwd)/$(basename -- "$settings_arg")"
}

run_task_compose() {
    task_windows=0
    if [[ ${1:-} == --windows-dev ]]; then task_windows=1; shift; fi
    local operation=$1 extra=$2 profile=$3 target=$4
    shift 4
    select_task_compose_settings "$@"
    load_compose_profile
    configure_site_compose
    printf 'Environnement : %s\n' "$mode" >&2
    local -a profiles=(--profile worker --profile scheduler) tail_args=("$operation")
    [[ -z $profile ]] || profiles=(--profile "$profile")
    [[ -z $extra ]] || tail_args+=("$extra")
    [[ -z $target ]] || tail_args+=("$target")
    exec "${compose[@]}" "${async[@]}" "${profiles[@]}" "${tail_args[@]}"
}
