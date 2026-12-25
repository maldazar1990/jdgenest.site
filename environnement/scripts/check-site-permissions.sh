#!/bin/sh
# Check as the same user and with the same mounts as PHP-FPM. Never modify data.
set -eu
root=${1:-/srv/site}
failed=0
uid=$(id -u)
gid=$(id -g)

check_directory() {
    path=$1
    if [ ! -d "$path" ]; then
        printf 'Répertoire requis absent : %s\n' "$path" >&2
        failed=1
    elif [ ! -r "$path" ] || [ ! -w "$path" ] || [ ! -x "$path" ]; then
        printf 'Accès lecture, écriture et traversée requis pour UID:GID %s:%s : %s\n' "$uid" "$gid" "$path" >&2
        failed=1
    fi
}

for relative in \
    storage \
    storage/app \
    storage/framework \
    storage/framework/cache \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    bootstrap/cache \
    bootstrap/cache/views \
    public/images
do
    check_directory "$root/$relative"
done

for relative in app config routes resources/views public; do
    path="$root/$relative"
    if [ ! -d "$path" ] || [ ! -r "$path" ] || [ ! -x "$path" ]; then
        printf 'Lecture et traversée requises pour UID:GID %s:%s : %s\n' "$uid" "$gid" "$path" >&2
        failed=1
    fi
done
if [ ! -r "$root/public/index.php" ]; then
    printf 'Fichier public/index.php illisible pour UID:GID %s:%s.\n' "$uid" "$gid" >&2
    failed=1
fi

if [ "$failed" -ne 0 ]; then
    echo 'Corriger les accès sur les seuls répertoires concernés, sans modifier récursivement les données existantes.' >&2
    exit 1
fi
