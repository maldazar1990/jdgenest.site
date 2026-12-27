#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
if [[ ${1:-} == --task ]]; then
    shift
    task_windows=false
    if [[ ${1:-} == --windows-dev ]]; then task_windows=true; shift; fi
    task_settings="$root/.env"
    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || { echo 'Fichier de configuration requis.' >&2; exit 64; }
        task_settings=$2; shift 2
    elif [[ -n ${JDGENEST_ENV_FILE:-} ]]; then
        task_settings=$JDGENEST_ENV_FILE
    elif $task_windows; then
        echo 'Configuration explicite requise sous Windows.' >&2; exit 64
    fi
    [[ $# -eq 4 ]] || { echo 'Usage : task migrate-legacy -- [--env-file FICHIER] SQL IMAGES STORAGE NOUVEAU_DOSSIER' >&2; exit 64; }
    set -- "$task_settings" "$@"
fi
if [[ $# -ne 5 ]]; then
    echo 'Usage : jdgenest migrate-legacy [--env-file FICHIER] SQL IMAGES STORAGE NOUVEAU_DOSSIER' >&2
    exit 64
fi
settings=$1
sql=$2
images=$3
storage=$4
output=$5
[[ -f "$settings" && -f "$sql" && -d "$images" && -d "$storage" ]] || { echo 'Fichier ou dossier source absent.' >&2; exit 1; }
umask 077
mkdir -m 700 -- "$output" || { echo 'Le dossier de sauvegarde doit être nouveau.' >&2; exit 1; }
output="$(cd -- "$output" && pwd)"
images="$(cd -- "$images" && pwd)"
storage="$(cd -- "$storage" && pwd)"
case "$sql" in
    *.sql.gz) gzip -t "$sql"; cp -- "$sql" "$output/database.sql.gz" ;;
    *.sql) gzip -c "$sql" > "$output/database.sql.gz" ;;
    *) echo 'Exporter MariaDB en .sql ou .sql.gz.' >&2; exit 64 ;;
esac
tar -C "$images" -czf "$output/images.tar.gz" .
tar -C "$storage" -czf "$output/storage.tar.gz" .
if command -v sha256sum >/dev/null 2>&1; then
    (cd "$output" && sha256sum database.sql.gz images.tar.gz storage.tar.gz > SHA256SUMS)
elif command -v shasum >/dev/null 2>&1; then
    (cd "$output" && shasum -a 256 database.sql.gz images.tar.gz storage.tar.gz > SHA256SUMS)
else
    echo 'Un outil SHA-256 est requis.' >&2; exit 1
fi
exec bash "$root/environnement/scripts/restore-isolated.sh" --all "$settings" "$output"
