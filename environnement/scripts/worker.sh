#!/bin/sh
set -eu
for n in "$WORKER_TIMEOUT" "$WORKER_MEMORY" "$WORKER_TRIES" "$WORKER_BACKOFF" "$WORKER_MAX_JOBS" "$WORKER_MAX_TIME" "$DB_QUEUE_RETRY_AFTER"; do
    case "$n" in ''|*[!0-9]*|0*) echo 'Invalid worker limit' >&2; exit 64 ;; esac
done
if [ "$QUEUE_CONNECTION" != database ] || [ "$((WORKER_TIMEOUT + 10))" -gt "$DB_QUEUE_RETRY_AFTER" ]; then
    echo 'Require database queue and retry_after >= timeout + 10' >&2
    exit 64
fi
php -r 'exit(extension_loaded("pcntl") ? 0 : 1);'
exec php artisan queue:work database --queue="$WORKER_QUEUES" --sleep=3 \
    --timeout="$WORKER_TIMEOUT" --tries="$WORKER_TRIES" --backoff="$WORKER_BACKOFF" \
    --memory="$WORKER_MEMORY" --max-jobs="$WORKER_MAX_JOBS" --max-time="$WORKER_MAX_TIME" \
    --no-interaction --quiet
