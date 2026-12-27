#!/bin/sh
set -eu
scripts=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT HUP INT TERM
mkdir -p "$fixture/storage/app" "$fixture/storage/framework/cache/data" \
    "$fixture/storage/framework/sessions" "$fixture/storage/framework/views" \
    "$fixture/storage/logs" "$fixture/bootstrap/cache/views" "$fixture/public/images" \
    "$fixture/app" "$fixture/config" "$fixture/routes" "$fixture/resources/views"
touch "$fixture/public/index.php"
sh "$scripts/check-site-permissions.sh" "$fixture"
rmdir "$fixture/storage/framework/cache/data"
if sh "$scripts/check-site-permissions.sh" "$fixture" > /dev/null 2>&1; then
    echo 'Un répertoire absent doit être refusé.' >&2
    exit 1
fi
echo 'Vérification des répertoires Laravel réussie.'
