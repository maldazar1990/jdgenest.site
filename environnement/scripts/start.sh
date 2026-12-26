#!/bin/sh
set -eu
sh /usr/local/bin/check-site-permissions
key=/run/secrets/app_key
for file in "$key" /run/secrets/db_password /run/secrets/redis_password; do
    if [ ! -s "$file" ] || [ ! -r "$file" ]; then
        printf 'Secret requis absent, vide ou illisible : %s\n' "${file##*/}" >&2
        exit 1
    fi
done
export APP_KEY="$(cat "$key")"
export DB_PASSWORD="$(cat /run/secrets/db_password)"
export REDIS_PASSWORD="$(cat /run/secrets/redis_password)"
if [ -f /run/secrets/mail_password ]; then
    if [ ! -s /run/secrets/mail_password ] || [ ! -r /run/secrets/mail_password ]; then
        echo 'Secret mail_password vide ou illisible.' >&2
        exit 1
    fi
    export MAIL_PASSWORD="$(cat /run/secrets/mail_password)"
fi
exec "$@"
