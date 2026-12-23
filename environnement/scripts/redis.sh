#!/bin/sh
set -eu
umask 077
printf 'requirepass %s\n' "$(cat /run/secrets/redis_password)" > /run/cache/redis.conf
chown redis:redis /run/cache/redis.conf
exec docker-entrypoint.sh redis-server /run/cache/redis.conf --save "" --appendonly no --maxmemory "$1" --maxmemory-policy allkeys-lru
