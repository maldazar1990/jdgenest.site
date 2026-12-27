#!/usr/bin/env bash
# Validate a required Linux data filesystem without evaluating the env file.
# Usage: bash data-mount.sh CONFIG [EXISTING_DATA_DIRECTORY ...]
check_data_mount() {
    local config=$1 key raw value mount uuid actual_mount actual_uuid path resolved prefix type source policy
    shift
    local -A data_settings=()
    local -a paths=("$@")
    [[ -f $config ]] || { echo 'Fichier de configuration introuvable.' >&2; return 1; }
    for key in JDGENEST_DATA_MOUNT JDGENEST_DATA_UUID JDGENEST_RESTART_POLICY DATABASE_MOUNT_TYPE DATABASE_MOUNT_SOURCE STORAGE_MOUNT_TYPE STORAGE_MOUNT_SOURCE IMAGES_MOUNT_TYPE IMAGES_MOUNT_SOURCE; do
        if [[ ${!key+x} ]]; then
            value=${!key}
        else
            raw=$(sed -nE "s/^[[:space:]]*${key}[[:space:]]*=[[:space:]]*(.*)$/\\1/p" "$config" | tail -n 1)
            value=$(printf '%s' "$raw" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
            if [[ $value == \"*\" || $value == \'*\' ]]; then
                value=${value:1:${#value}-2}
            elif [[ $value == *'#'* ]]; then
                echo "Commentaires en fin de valeur interdits pour $key." >&2; return 1
            fi
        fi
        # No expansion, escapes, or shell evaluation; avoid interpreting an
        # env value differently from Compose.
        [[ $value != *'$'* && $value != *'`'* && $value != *'\'* && $value != *$'\n'* ]] || {
            echo "Valeur non littérale interdite pour $key." >&2; return 1;
        }
        data_settings[$key]=$value
    done
    mount=${data_settings[JDGENEST_DATA_MOUNT]}
    uuid=${data_settings[JDGENEST_DATA_UUID]}
    policy=${data_settings[JDGENEST_RESTART_POLICY]:-unless-stopped}
    for prefix in DATABASE STORAGE IMAGES; do
        type=${data_settings[${prefix}_MOUNT_TYPE]:-volume}
        source=${data_settings[${prefix}_MOUNT_SOURCE]}
        case $type in
            volume) ;;
            bind)
                [[ $policy == no ]] || { echo 'Les chemins externes exigent JDGENEST_RESTART_POLICY=no.' >&2; return 1; }
                [[ $source == /* ]] || { echo "Chemin absolu requis pour ${prefix}_MOUNT_SOURCE." >&2; return 1; }
                paths+=("$source")
                ;;
            *) echo "Type de montage invalide pour $prefix." >&2; return 1 ;;
        esac
    done
    if [[ -z $mount && -z $uuid && ${#paths[@]} -eq 0 ]]; then return 0; fi
    [[ -n $mount && -n $uuid && $mount == /* && $mount != / && $uuid =~ ^[[:alnum:]-]+$ ]] || {
        echo 'JDGENEST_DATA_MOUNT et JDGENEST_DATA_UUID valides sont requis ensemble.' >&2; return 1;
    }
    [[ $(uname -s) == Linux ]] && command -v findmnt >/dev/null 2>&1 || {
        echo 'Le contrôle du disque de données exige Linux et findmnt.' >&2; return 1;
    }
    [[ -d $mount && ! -L $mount ]] || { echo 'Point de montage des données absent.' >&2; return 1; }
    mount=$(cd -- "$mount" && pwd -P) || return 1
    for path in "$mount" "${paths[@]}"; do
        [[ -d $path ]] || { echo 'Répertoire de données absent.' >&2; return 1; }
        resolved=$(cd -- "$path" && pwd -P) || return 1
        [[ $resolved == "$mount" || $resolved == "$mount/"* ]] || {
            echo 'Répertoire de données hors du disque configuré.' >&2; return 1;
        }
        actual_mount=$(findmnt -rn -T "$resolved" -o TARGET) || return 1
        actual_uuid=$(findmnt -rn -T "$resolved" -o UUID) || return 1
        [[ $actual_mount == "$mount" && $actual_uuid == "$uuid" ]] || {
            echo 'Disque de données absent, montage différent ou UUID incorrect.' >&2; return 1;
        }
    done
}

# Windows local checks the configured bind paths without Linux UUID semantics.
check_windows_data_mount() {
    local config=$1 key raw value prefix type source policy resolved
    local -A data_settings=()
    [[ -f $config ]] || { echo 'Fichier de configuration introuvable.' >&2; return 1; }
    for key in JDGENEST_RESTART_POLICY DATABASE_MOUNT_TYPE DATABASE_MOUNT_SOURCE STORAGE_MOUNT_TYPE STORAGE_MOUNT_SOURCE IMAGES_MOUNT_TYPE IMAGES_MOUNT_SOURCE; do
        if [[ ${!key+x} ]]; then
            value=${!key}
        else
            raw=$(sed -nE "s/^[[:space:]]*${key}[[:space:]]*=[[:space:]]*([^#]*).*/\\1/p" "$config" | tail -n 1)
            value=$(printf '%s' "$raw" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
            value=${value#\"}; value=${value%\"}
            value=${value#\'}; value=${value%\'}
        fi
        data_settings[$key]=$value
    done
    policy=${data_settings[JDGENEST_RESTART_POLICY]}
    for prefix in DATABASE STORAGE IMAGES; do
        type=${data_settings[${prefix}_MOUNT_TYPE]:-volume}
        source=${data_settings[${prefix}_MOUNT_SOURCE]}
        case $type in
            volume) ;;
            bind)
                [[ $policy == no ]] || { echo 'Les chemins externes exigent JDGENEST_RESTART_POLICY=no.' >&2; return 1; }
                [[ $source =~ ^[A-Za-z]:[/\\] || $source == \\\\* || $source == /* ]] || { echo "Chemin absolu requis pour ${prefix}_MOUNT_SOURCE." >&2; return 1; }
                resolved=$(cygpath -u "$source") || return 1
                [[ -d $resolved ]] || { echo "Répertoire de données absent : $prefix." >&2; return 1; }
                ;;
            *) echo "Type de montage invalide pour $prefix." >&2; return 1 ;;
        esac
    done
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    [[ $# -ge 1 ]] || { echo 'Usage : data-mount.sh CONFIG [DOSSIER ...]' >&2; exit 64; }
    check_data_mount "$@"
fi
