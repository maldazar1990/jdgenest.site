#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../storage-common.sh"
fixture=$(mktemp -d)
fixture=$(cd -- "$fixture" && pwd -P)
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/disk" "$fixture/disk/archive" "$fixture/outside"
config="$fixture/config"
: > "$config"
check_backup_mount "$config" "$fixture/outside/new"
printf 'JDGENEST_BACKUP_MOUNT=%s\nJDGENEST_BACKUP_UUID=test-uuid\n' "$fixture/disk" > "$config"
uname() { printf 'Linux\n'; }
findmnt() {
    case "${*: -1}" in
        TARGET) printf '%s\n' "$fixture/disk" ;;
        UUID) printf '%s\n' "${TEST_UUID:-test-uuid}" ;;
    esac
}
check_backup_mount "$config" "$fixture/disk/new"
check_backup_mount "$config" "$fixture/disk/archive"
if check_backup_mount "$config" "$fixture/outside/new" 2>/dev/null; then exit 1; fi
if TEST_UUID=wrong check_backup_mount "$config" "$fixture/disk/new" 2>/dev/null; then exit 1; fi
rm -rf -- "$fixture/disk"
if check_backup_mount "$config" "$fixture/disk/new" 2>/dev/null; then exit 1; fi
echo 'Contrôles du disque de sauvegarde réussis (findmnt simulé).'
