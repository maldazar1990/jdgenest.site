#!/usr/bin/env bash
# Assemble a production-only directory from explicit repository paths.
set -euo pipefail
umask 077

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
if [[ $# != 4 ]]; then
    echo 'Usage : build-production-kit.sh DEST REVISION SITE_DIGEST WEB_DIGEST' >&2
    exit 64
fi
destination=$1 revision=$2 site_digest=$3 web_digest=$4
[[ $revision =~ ^[0-9a-f]{40}$ && $site_digest =~ ^sha256:[0-9a-f]{64}$ && $web_digest =~ ^sha256:[0-9a-f]{64}$ ]] || {
    echo 'Révision ou digest invalide.' >&2; exit 64;
}
[[ ! -e $destination && ! -L $destination ]] || { echo 'La destination existe déjà.' >&2; exit 1; }
mkdir -- "$destination"
destination=$(cd -- "$destination" && pwd -P)

files=(
    docker-compose.yml
    environnement/prod.yml environnement/async.yml
    environnement/secrets-file.yml environnement/secrets-env.yml
    environnement/config/mariadb.defaults environnement/config/laravel.defaults
    environnement/config/production.example
    environnement/config/mail-secret-file.yml environnement/config/mail-secret-env.yml
    environnement/config/mail-secret-async.yml
    environnement/docs/aide.txt environnement/docs/init.txt
    environnement/scripts/artisan.sh environnement/scripts/backup.sh
    environnement/scripts/check.php environnement/scripts/compose-context.sh
    environnement/scripts/import-laravel-env.sh environnement/scripts/init-local.php
    environnement/scripts/init.sh environnement/scripts/permissions.sh
    environnement/scripts/permissions-volume.sh environnement/scripts/prepare-secrets.sh
    environnement/scripts/receive-key.php environnement/scripts/redis.sh
    environnement/scripts/release.sh environnement/scripts/restore-isolated.sh
    environnement/scripts/secret-mode.sh environnement/scripts/secrets-menu.sh
    environnement/scripts/site.sh environnement/scripts/storage-common.sh
)
for file in "${files[@]}"; do
    [[ -f $root/$file && ! -L $root/$file ]] || { echo "Fichier requis absent : $file" >&2; exit 1; }
    mkdir -p -- "$destination/$(dirname -- "$file")"
    cp -- "$root/$file" "$destination/$file"
done
# The production template is also the source used by `init` for a new setup.
cp -- "$root/environnement/config/production.example" "$destination/.env.example"

# Derive the production interface from the source Taskfile to prevent two
# independently maintained implementations. Fail when an expected task vanishes.
awk '
    BEGIN {
        split("default _compose-action _service init config doctor install start stop restart status logs update rollback artisan backup restore _special permissions worker scheduler stop-worker stop-scheduler apply", names, " ")
        for (i in names) keep[names[i]] = 1
    }
    { sub(/\r$/, "") }
    /^  [a-zA-Z_][a-zA-Z0-9_-]*:/ {
        name=$1; sub(/:$/, "", name); selected=(name in keep)
        if (selected) seen[name]=1
    }
    NR <= 5 || selected { print }
    END { for (name in keep) if (!(name in seen)) { print "Tâche absente : " name > "/dev/stderr"; error=1 }; exit error }
' "$root/Taskfile.yml" > "$destination/Taskfile.yml"

# Hash both names and contents in a stable order, independently of Git metadata.
[[ -d $root/code/database/migrations ]] || { echo 'Migrations absentes.' >&2; exit 1; }
if [[ -n $(find "$root/code/database/migrations" -type l -print -quit) ]]; then
    echo 'Lien symbolique interdit dans les migrations.' >&2; exit 1
fi
if command -v sha256sum >/dev/null 2>&1; then
    hash_command=(sha256sum)
elif command -v shasum >/dev/null 2>&1; then
    hash_command=(shasum -a 256)
else
    echo 'sha256sum ou shasum requis.' >&2; exit 1
fi
migrations_digest=$(
    cd "$root"
    files=$(find code/database/migrations -type f -name '*.php' -print | LC_ALL=C sort)
    [[ -n $files ]] || { echo 'Aucune migration présente.' >&2; exit 1; }
    printf '%s\n' "$files" |
        while IFS= read -r file; do
            [[ $file =~ ^code/database/migrations/[a-zA-Z0-9_./-]+\.php$ ]] || {
                echo 'Chemin de migration non pris en charge.' >&2; exit 1;
            }
            "${hash_command[@]}" "$file"
        done |
        "${hash_command[@]}" | cut -d ' ' -f 1
)
[[ $migrations_digest =~ ^[0-9a-f]{64}$ ]] || { echo 'Empreinte des migrations invalide.' >&2; exit 1; }
printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=sha256:%s\n' "$revision" "$site_digest" "$web_digest" "$migrations_digest" > "$destination/release.manifest"
cp -- "$root/environnement/docs/production-kit.md" "$destination/README.md"
printf 'Kit assemblé : %s\n' "$destination"
