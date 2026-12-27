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

if [[ $# -ne 2 || ! -f "$1" ]]; then
    echo 'Usage: jdgenest backup [--env-file FICHIER] NOUVEAU_DOSSIER' >&2
    exit 64
fi
project_root="$root"
settings="$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")"
if command -v cygpath >/dev/null 2>&1; then
    settings="$(cygpath -w "$settings")"
    project_root="$(cygpath -w "$root")"
    export MSYS_NO_PATHCONV=1
fi
output="$2"
source "$root/environnement/scripts/backup-mount.sh"
check_backup_mount "$1" "$output"
umask 077
if ! mkdir -m 700 -- "$output"; then
    echo 'Le dossier de destination doit être nouveau.' >&2
    exit 1
fi
output="$(cd -- "$output" && pwd)"
cd "$root"
compose=(docker compose --project-directory "$project_root")
if $windows_dev; then compose+=(--env-file environnement/config/dev.defaults); fi
compose+=(--env-file "$settings" -f docker-compose.yml)
if $windows_dev; then compose+=(-p jdgenest-dev -f environnement/dev.yml); fi
source "$root/environnement/scripts/secret-mode.sh"
compose+=(-f "$project_root/environnement/secrets-$secret_mode.yml")

# The database credentials remain in the container. A failed dump aborts the backup.
archives=()
if [[ $scope != files ]]; then
"${compose[@]}" exec -T db sh -ec '
  export MYSQL_PWD="$(cat /run/secrets/db_password)"
  exec mariadb-dump --no-defaults -u "$MARIADB_USER" --single-transaction --quick \
    --routines --events --triggers --hex-blob --default-character-set=utf8mb4 -- "$MARIADB_DATABASE"
' | gzip -9 > "$output/database.sql.gz"
archives+=(database.sql.gz)
fi

# Storage may contain sensitive files. Keep the complete archive private.
if [[ $scope != db ]]; then
for volume in images storage; do
    case "$volume" in
        images) source=/srv/site/public/images ;;
        storage) source=/srv/site/storage ;;
    esac
    "${compose[@]}" exec -T site tar -C "$source" -czf - . > "$output/$volume.tar.gz"
    archives+=("$volume.tar.gz")
    tar -tzf "$output/$volume.tar.gz" >/dev/null
done
fi

(cd "$output" && gzip -t "${archives[@]}")
if command -v sha256sum >/dev/null 2>&1; then
    (cd "$output" && sha256sum "${archives[@]}" > SHA256SUMS)
elif command -v shasum >/dev/null 2>&1; then
    (cd "$output" && shasum -a 256 "${archives[@]}" > SHA256SUMS)
else
    echo 'Un outil SHA-256 est requis. Les fichiers incomplets restent dans le dossier créé.' >&2
    exit 1
fi
echo "Sauvegarde créée dans $output"
echo "Les copies SQL et fichiers sont successives. Assurer une fenêtre sans écriture pour une sauvegarde cohérente."
echo 'Conserver la clé Laravel séparément et tester la restauration.'
