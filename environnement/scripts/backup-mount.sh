#!/usr/bin/env bash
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
