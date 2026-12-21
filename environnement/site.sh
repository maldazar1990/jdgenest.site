#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
if [[ $# -lt 2 || ! -f "$1" ]]; then
    echo "Usage: bash environnement/site.sh fichier-paramètres {config|build|start|stop|restart|status|logs|worker|scheduler|stop-worker|stop-scheduler}" >&2
    exit 64
fi
settings="$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")"
action="$2"
compose=(docker compose --project-directory "$root" --env-file "$settings" -f environnement/services.yml)
async=(-f environnement/async.yml)
case "$action" in
    config) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet ;;
    build) "${compose[@]}" build site web ;;
    start) "${compose[@]}" up -d --wait --no-build ;;
    stop) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler stop ;;
    restart) "${compose[@]}" restart ;;
    status) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps ;;
    logs) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler logs --tail=100 ;;
    worker) "${compose[@]}" "${async[@]}" --profile worker up -d --no-build worker ;;
    scheduler) "${compose[@]}" "${async[@]}" --profile scheduler up -d --no-build scheduler ;;
    stop-worker) "${compose[@]}" "${async[@]}" --profile worker stop worker ;;
    stop-scheduler) "${compose[@]}" "${async[@]}" --profile scheduler stop scheduler ;;
    *) echo "Commande inconnue" >&2; exit 64 ;;
esac
