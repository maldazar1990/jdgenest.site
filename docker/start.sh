#!/bin/sh
set -eu
test "$APP_ENV" = local
test "$DB_CONNECTION" = sqlite
test "$DB_DATABASE" = /srv/site/storage/synthetic.sqlite
test -f .isolated-test
umask 077
if [ ! -f storage/local.key ]; then
    php -r 'echo "base64:".base64_encode(random_bytes(32));' > storage/local.key
fi
export APP_KEY="$(cat storage/local.key)"
touch "$DB_DATABASE"
php artisan migrate --no-interaction
php docker/fixtures.php
cd public
exec php -S 0.0.0.0:8000 ../vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php
