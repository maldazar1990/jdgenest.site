#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
project="$fixture/project with spaces"
mkdir -p "$project/environnement/scripts" "$project/environnement/docs"
cp "$root/environnement/scripts/site.sh" "$root/environnement/scripts/compose-context.sh" "$root/environnement/scripts/storage-common.sh" "$root/environnement/scripts/init.sh" "$project/environnement/scripts/"
printf '%s\n' 'AIDE GENERALE' > "$project/environnement/docs/aide.txt"
printf '%s\n' 'AIDE DEVELOPPEMENT' > "$project/environnement/docs/aide-dev.txt"
printf '%s\n' 'AIDE INIT' > "$project/environnement/docs/init.txt"
printf 'SITE_ENV=local\n' > "$project/.env"
printf 'SITE_ENV=production\n' > "$fixture/session.env"
printf 'SITE_ENV=local\n' > "$fixture/explicit.env"
export JDGENEST_ENV_FILE="$fixture/session.env"
bash "$project/environnement/scripts/site.sh" help > "$fixture/output"
if grep -q 'AIDE DEVELOPPEMENT' "$fixture/output"; then echo 'Profil de session ignoré.' >&2; exit 1; fi
bash "$project/environnement/scripts/site.sh" help "$fixture/explicit.env" > "$fixture/output"
grep -q 'AIDE DEVELOPPEMENT' "$fixture/output" || { echo 'Priorité du fichier explicite incorrecte.' >&2; exit 1; }
if JDGENEST_ENV_FILE="$fixture/missing" bash "$project/environnement/scripts/site.sh" worker > /dev/null 2>&1; then
    echo 'Configuration de session absente acceptée.' >&2; exit 1
fi
JDGENEST_ENV_FILE="$fixture/missing" bash "$project/environnement/scripts/init.sh" --help > "$fixture/output"
grep -q 'AIDE INIT' "$fixture/output"
(
    root=$project
    source "$project/environnement/scripts/storage-common.sh"
    archive_task_args --db "$fixture/archive"
    [[ ${archive_args[1]} == "$fixture/session.env" ]]
    archive_task_args --env-file "$fixture/explicit.env" --files "$fixture/archive"
    [[ ${archive_args[1]} == "$fixture/explicit.env" ]]
    if JDGENEST_ENV_FILE="$fixture/missing" archive_task_args "$fixture/archive" 2>/dev/null; then exit 1; fi
)
echo 'JDGENEST_ENV_FILE : sélection synthétique vérifiée.'
