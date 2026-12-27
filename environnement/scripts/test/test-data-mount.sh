#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../storage-common.sh"
fixture=$(mktemp -d)
fixture=$(cd -- "$fixture" && pwd -P)
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/disk/data" "$fixture/outside"
config=$fixture/config
: > "$config"
check_data_mount "$config"
if check_data_mount "$config" "$fixture/disk/data" 2>/dev/null; then exit 1; fi
printf 'JDGENEST_DATA_MOUNT="%s"\nJDGENEST_DATA_UUID=test-uuid\n' "$fixture/disk" > "$config"
uname() { printf 'Linux\n'; }
findmnt() {
    case "${*: -1}" in
        TARGET) printf '%s\n' "${TEST_MOUNT:-$fixture/disk}" ;;
        UUID) printf '%s\n' "${TEST_UUID:-test-uuid}" ;;
    esac
}
check_data_mount "$config" "$fixture/disk/data"
printf 'DATABASE_MOUNT_TYPE=bind\nDATABASE_MOUNT_SOURCE=%s\nJDGENEST_RESTART_POLICY=no\n' "$fixture/disk/data" >> "$config"
check_data_mount "$config"
if JDGENEST_RESTART_POLICY=unless-stopped check_data_mount "$config" 2>/dev/null; then exit 1; fi
if DATABASE_MOUNT_SOURCE="$fixture/outside" check_data_mount "$config" 2>/dev/null; then exit 1; fi
if DATABASE_MOUNT_TYPE=invalid check_data_mount "$config" 2>/dev/null; then exit 1; fi
if TEST_UUID=wrong check_data_mount "$config" "$fixture/disk/data" 2>/dev/null; then exit 1; fi
if TEST_MOUNT="$fixture" check_data_mount "$config" "$fixture/disk/data" 2>/dev/null; then exit 1; fi
if check_data_mount "$config" "$fixture/outside" 2>/dev/null; then exit 1; fi
if check_data_mount "$config" "$fixture/disk/missing" 2>/dev/null; then exit 1; fi
if JDGENEST_DATA_UUID=wrong check_data_mount "$config" "$fixture/disk/data" 2>/dev/null; then exit 1; fi
printf '%s\n' 'Contrôle du disque de données réussi (findmnt simulé).'
