#!/bin/sh
set -eu
for dir in /srv/site /srv/site/vendor /tmp/composer-cache; do
    if [ ! -d "$dir" ] || [ ! -w "$dir" ] || [ ! -x "$dir" ]; then
        printf 'Composer : écriture et traversée requises pour UID:GID %s:%s : %s\n' "$(id -u)" "$(id -g)" "$dir" >&2
        exit 1
    fi
done
exec composer "$@"
