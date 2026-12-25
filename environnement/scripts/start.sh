#!/bin/sh
set -eu
sh /usr/local/bin/check-site-permissions
key=/run/secrets/app_key
for file in "$key" /run/secrets/db_password /run/secrets/redis_password; do
    test -s "$file" || exit 1
done
export APP_KEY="$(cat "$key")"
export DB_PASSWORD="$(cat /run/secrets/db_password)"
export REDIS_PASSWORD="$(cat /run/secrets/redis_password)"
if [ -f /run/secrets/mail_password ]; then
    test -s /run/secrets/mail_password || exit 1
    export MAIL_PASSWORD="$(cat /run/secrets/mail_password)"
fi
exec "$@"
