#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
if [[ ${1:-} == --task ]]; then
    shift
    source "$root/environnement/scripts/archive-task-args.sh"
    archive_task_args "$@"
    set -- "${archive_args[@]}"
fi
windows_dev=false
if [[ ${1:-} == --windows-dev ]]; then windows_dev=true; shift; fi
scope=all
case ${1:-} in --db|--files|--all) scope=${1#--}; shift ;; esac

if [[ $# -ne 2 || ! -f "$1" || ! -d "$2" ]]; then
    echo 'Usage: jdgenest restore [--env-file FICHIER] DOSSIER_SAUVEGARDE' >&2
    exit 64
fi
source "$root/environnement/scripts/backup-mount.sh"
check_backup_mount "$1" "$2"
project_root="$root"
settings="$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")"
archive="$(cd -- "$2" && pwd)"
if command -v cygpath >/dev/null 2>&1; then
    settings="$(cygpath -w "$settings")"
    project_root="$(cygpath -w "$root")"
    export MSYS_NO_PATHCONV=1
fi
cd "$archive"
# Reject unexpected checksum paths before asking the checksum program to open files.
LC_ALL=C awk -v scope="$scope" '
    NF != 2 || length($1) != 64 || $1 ~ /[^0-9a-fA-F]/ { exit 1 }
    { sub(/^\*/, "", $2) }
    $2 != "database.sql.gz" && $2 != "images.tar.gz" && $2 != "storage.tar.gz" { exit 1 }
    { if (++seen[$2] > 1) exit 1 }
    END {
        if (scope != "files" && !seen["database.sql.gz"]) exit 1
        if (scope != "db" && (!seen["images.tar.gz"] || !seen["storage.tar.gz"])) exit 1
    }
' SHA256SUMS
# Verify the selected entries, allowing a subset of a complete backup.
checksums=$(LC_ALL=C awk -v scope="$scope" '
    { name=$2; sub(/^\*/, "", name) }
    (scope != "files" && name == "database.sql.gz") || (scope != "db" && name != "database.sql.gz") { print }
' SHA256SUMS)
if command -v sha256sum >/dev/null 2>&1; then
    printf '%s\n' "$checksums" | sha256sum -c --status -
elif command -v shasum >/dev/null 2>&1; then
    printf '%s\n' "$checksums" | shasum -a 256 -c - >/dev/null
else
    echo 'Un outil SHA-256 est requis.' >&2
    exit 1
fi
if [[ $scope != files ]]; then gzip -t database.sql.gz; fi
if [[ $scope != db ]]; then
for file in images.tar.gz storage.tar.gz; do
    gzip -t "$file"
    # Reject links, devices, absolute paths, traversal and escaped file names.
    tar -tvzf "$file" | LC_ALL=C awk 'substr($0,1,1) != "-" && substr($0,1,1) != "d" { exit 1 }'
    tar -tzf "$file" | LC_ALL=C awk '
        /^\// || /(^|\/)\.\.(\/|$)/ || /\\/ { exit 1 }
    '
done
fi

# Only restore backups made by this project and kept in a trusted location.
# A new, unpredictable Compose project keeps all target volumes separate.
suffix="$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
if [[ ! "$suffix" =~ ^[0-9a-f]{16}$ ]]; then
    echo 'Impossible de créer un identifiant de restauration.' >&2
    exit 1
fi
project="jdg-restore-$suffix"
# A local .env may select persistent volumes for the active installation.
# Always override those names for the isolated restore.
export DATABASE_VOLUME="${project}_database"
export IMAGES_VOLUME="${project}_images"
export STORAGE_VOLUME="${project}_storage"
# Never bind a restoration to the active installation's host directories.
export DATABASE_MOUNT_TYPE=volume DATABASE_MOUNT_SOURCE=database
export IMAGES_MOUNT_TYPE=volume IMAGES_MOUNT_SOURCE=images
export STORAGE_MOUNT_TYPE=volume STORAGE_MOUNT_SOURCE=storage
for volume in database images storage; do
    if docker volume inspect "${project}_$volume" >/dev/null 2>&1; then
        echo 'Le volume cible existe déjà.' >&2
        exit 1
    fi
done
cd "$root"
compose=(docker compose --project-directory "$project_root")
if $windows_dev; then compose+=(--env-file environnement/config/dev.defaults); fi
compose+=(--env-file "$settings" -p "$project" -f docker-compose.yml)
if $windows_dev; then compose+=(-f environnement/dev.yml); fi
source "$root/environnement/scripts/secret-mode.sh"
compose+=(-f "$project_root/environnement/secrets-$secret_mode.yml")
echo "Projet isolé créé : $project"
if [[ $scope != files ]]; then
"${compose[@]}" up -d --wait db
gzip -dc "$archive/database.sql.gz" | "${compose[@]}" exec -T db sh -ec '
    export MYSQL_PWD="$(cat /run/secrets/db_root)"
    exec mariadb --no-defaults --binary-mode -u root -- "$MARIADB_DATABASE"
'
fi
if [[ $scope != db ]]; then
"${compose[@]}" run --rm -T --no-deps --entrypoint sh site /usr/local/bin/check-site-permissions
for volume in images storage; do
    case "$volume" in
        images) target=/srv/site/public/images ;;
        storage) target=/srv/site/storage ;;
    esac
    "${compose[@]}" run --rm -T --no-deps --entrypoint tar site \
        -xzf - --no-same-owner --no-same-permissions -C "$target" < "$archive/$volume.tar.gz"
done
"${compose[@]}" run --rm -T --no-deps --entrypoint sh site /usr/local/bin/check-site-permissions
"${compose[@]}" run --rm -T --no-deps --pull never --entrypoint sh web /docker-entrypoint.d/40-check-permissions.sh
fi
echo "Restauration isolée terminée dans $project. Les volumes sont conservés."
echo "Le projet ne démarre pas automatiquement le site, le worker ou le planificateur."
