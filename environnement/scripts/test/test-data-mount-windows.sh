#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../storage-common.sh"
command -v cygpath >/dev/null 2>&1 || { echo 'Git Bash et cygpath sont requis.' >&2; exit 1; }
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/données avec espaces"
path=$(cygpath -m "$fixture/données avec espaces")
config="$fixture/config.env"
printf 'DATABASE_MOUNT_TYPE=bind\nDATABASE_MOUNT_SOURCE="%s"\nJDGENEST_RESTART_POLICY=no\n' "$path" > "$config"
check_windows_data_mount "$config"
if JDGENEST_RESTART_POLICY=always check_windows_data_mount "$config" 2>/dev/null; then echo 'Politique de redémarrage invalide acceptée.' >&2; exit 1; fi
if DATABASE_MOUNT_SOURCE='C:/dossier-synthetique-inexistant' check_windows_data_mount "$config" 2>/dev/null; then echo 'Dossier absent accepté.' >&2; exit 1; fi
if DATABASE_MOUNT_SOURCE='chemin-relatif' check_windows_data_mount "$config" 2>/dev/null; then echo 'Chemin relatif accepté.' >&2; exit 1; fi
if DATABASE_MOUNT_TYPE=invalid check_windows_data_mount "$config" 2>/dev/null; then echo 'Type de montage invalide accepté.' >&2; exit 1; fi
echo 'Contrôles Windows des montages synthétiques : OK.'
