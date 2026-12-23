#!/usr/bin/env bash
# Invoke a single Artisan command from an existing cron job or process supervisor.
set -euo pipefail
if [[ $# -lt 2 || ! -f "$1" ]]; then
    echo 'Usage: bash environnement/artisan.sh /path/to/stack.defaults command [arguments]' >&2
    exit 64
fi
params="$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")"
shift
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
exec docker compose --project-directory "$root" --env-file "$params" \
    -f environnement/services.yml exec -T site sh /usr/local/bin/site-start php artisan "$@"
