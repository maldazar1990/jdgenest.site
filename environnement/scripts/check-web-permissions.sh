#!/bin/sh
set -eu
# The master is root; test access as the unprivileged Nginx worker.
if ! su -s /bin/sh nginx -c 'test -d /srv/site/public && test -r /srv/site/public && test -x /srv/site/public && test -r /srv/site/public/index.php && test -d /srv/site/public/images && test -r /srv/site/public/images && test -x /srv/site/public/images'; then
    echo 'Nginx ne peut pas lire ou traverser public/images (utilisateur nginx). Vérifier les permissions du montage.' >&2
    exit 1
fi
