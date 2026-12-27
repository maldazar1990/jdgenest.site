#!/usr/bin/env bash
# Validate a required Linux data filesystem without evaluating the env file.
# Source this file and call check_data_mount with a configuration and optional directories.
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


# Optional guard for archives on a Linux-mounted disk. Never source the env file.
check_backup_mount() {
    local config=$1 path=$2 key line value mount uuid parent actual_mount actual_uuid
    local -A values=()
    for key in JDGENEST_BACKUP_MOUNT JDGENEST_BACKUP_UUID; do
        line=$(sed -nE "s/^[[:space:]]*${key}[[:space:]]*=[[:space:]]*([^#]*).*/\\1/p" "$config" | tail -n 1)
        value=$(printf '%s' "$line" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        value=${value#\"}; value=${value%\"}
        value=${value#\'}; value=${value%\'}
        values[$key]=${!key-$value}
    done
    mount=${values[JDGENEST_BACKUP_MOUNT]}
    uuid=${values[JDGENEST_BACKUP_UUID]}
    [[ -n $mount || -n $uuid ]] || return 0
    [[ -n $mount && -n $uuid && $mount == /* && $mount != / && $uuid =~ ^[a-zA-Z0-9-]+$ ]] || {
        echo 'JDGENEST_BACKUP_MOUNT et JDGENEST_BACKUP_UUID doivent être définis ensemble.' >&2; return 1;
    }
    [[ $(uname -s) == Linux ]] && command -v findmnt >/dev/null 2>&1 || {
        echo 'La vérification UUID des sauvegardes exige Linux et findmnt.' >&2; return 1;
    }
    [[ -d $mount && ! -L $mount ]] || { echo 'Point de montage de sauvegarde absent.' >&2; return 1; }
    mount=$(cd -- "$mount" && pwd -P)
    # Resolve the existing parent before creating anything, including through symlinks.
    if [[ -d $path ]]; then parent=$path; else parent=$(dirname -- "$path"); fi
    [[ -d $parent ]] || { echo 'Le dossier parent de sauvegarde est absent.' >&2; return 1; }
    parent=$(cd -- "$parent" && pwd -P)
    [[ $parent == "$mount" || $parent == "$mount/"* ]] || {
        echo 'La sauvegarde doit se trouver sur le point de montage configuré.' >&2; return 1;
    }
    actual_mount=$(findmnt -rn -T "$parent" -o TARGET) || return 1
    actual_uuid=$(findmnt -rn -T "$parent" -o UUID) || return 1
    [[ $actual_mount == "$mount" && $actual_uuid == "$uuid" ]] || {
        echo 'Disque de sauvegarde absent ou UUID incorrect.' >&2; return 1;
    }
}

# Normalise l'interface Task avant l'entrée des scripts de sauvegarde/restauration.
# Le script appelant fournit root et reçoit archive_args.
archive_task_args() {
    local windows=false settings scope=--all
    if [[ ${1:-} == --windows-dev ]]; then windows=true; shift; fi
    settings="$root/.env"
    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || { echo 'Fichier de configuration requis.' >&2; return 64; }
        settings=$2
        windows=false
        shift 2
    elif [[ -n ${JDGENEST_ENV_FILE:-} ]]; then
        settings=$JDGENEST_ENV_FILE
        windows=false
    fi
    case ${1:-} in --db|--files|--all) scope=$1; shift ;; esac
    [[ $# -eq 1 && $1 != --* && -f $settings ]] || {
        echo 'Usage : task backup|restore -- [--env-file FICHIER] [--db|--files|--all] DOSSIER' >&2
        return 64
    }
    archive_args=()
    if $windows; then archive_args+=(--windows-dev); fi
    archive_args+=("$scope" "$settings" "$1")
}
