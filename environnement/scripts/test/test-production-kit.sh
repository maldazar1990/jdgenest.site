#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
revision=0123456789012345678901234567890123456789
digest=sha256:0123456789012345678901234567890123456789012345678901234567890123
builder="$root/environnement/scripts/build-production-kit.sh"
bash "$builder" "$work/kit" "$revision" "$digest" "$digest" > /dev/null
[[ $(wc -l < "$work/kit/release.manifest") -eq 4 ]]
grep -Fxq "REVISION=$revision" "$work/kit/release.manifest"
grep -Fxq "SITE_DIGEST=$digest" "$work/kit/release.manifest"
grep -Fxq "WEB_DIGEST=$digest" "$work/kit/release.manifest"
grep -Eq '^MIGRATIONS_DIGEST=sha256:[0-9a-f]{64}$' "$work/kit/release.manifest"
# A Windows checkout may contain CRLF even when this script runs under Linux.
# Assemble again from a fixture so the tracked Taskfile remains untouched.
mkdir -p "$work/crlf-source/code/database" "$work/crlf-source/environnement/docs"
cp -R "$work/kit/." "$work/crlf-source/"
cp -R "$root/code/database/migrations" "$work/crlf-source/code/database/"
cp "$builder" "$work/crlf-source/environnement/scripts/build-production-kit.sh"
cp "$root/environnement/docs/production-kit.md" "$work/crlf-source/environnement/docs/production-kit.md"
awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }' "$root/Taskfile.yml" > "$work/crlf-source/Taskfile.yml"
bash "$work/crlf-source/environnement/scripts/build-production-kit.sh" "$work/crlf-kit" "$revision" "$digest" "$digest" > /dev/null
if grep -q $'\r' "$work/crlf-kit/Taskfile.yml"; then
    echo 'Le Taskfile généré contient des fins de ligne CRLF.' >&2; exit 1
fi
for path in docker-compose.yml Taskfile.yml .env.example environnement/scripts/release.sh environnement/scripts/redis.sh environnement/config/mariadb.defaults; do
    [[ -f $work/kit/$path ]] || { echo "Fichier manquant : $path" >&2; exit 1; }
done
for path in .git .github .agents code environnement/Dockerfile environnement/dev.yml environnement/scripts/test; do
    [[ ! -e $work/kit/$path ]] || { echo "Fichier interdit : $path" >&2; exit 1; }
done
if bash "$builder" "$work/kit" "$revision" "$digest" "$digest" > /dev/null 2>&1 ||
   bash "$builder" "$work/bad" invalid "$digest" "$digest" > /dev/null 2>&1; then
    echo 'Destination existante ou manifeste invalide accepté.' >&2; exit 1
fi
if [[ -n ${TASK:-} ]] || command -v task > /dev/null 2>&1; then
    task_binary=${TASK:-task}
    # Task forces ANSI colors in CI even when stdout is redirected. Exercise
    # that environment explicitly while requesting parseable plain text.
    (cd "$work/kit" && CI=true GITHUB_ACTIONS=true "$task_binary" --color=false --list) > "$work/tasks"
    for name in init install config start stop restart status logs doctor update rollback artisan backup restore permissions worker scheduler stop-worker stop-scheduler apply; do
        grep -Eq "[* ]$name:" "$work/tasks" || { echo "Tâche absente : $name" >&2; exit 1; }
    done
    if grep -Eq '[* ](test|node|composer|build):' "$work/tasks"; then
        echo 'Une tâche de développement figure dans le kit.' >&2; exit 1
    fi
fi
echo 'Assemblage du kit de production : OK.'
