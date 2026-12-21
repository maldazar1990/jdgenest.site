#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
if [[ ${1:-} == help || ${1:-} == --help || ${1:-} == -h ]]; then
    cat environnement/aide.txt
    exit 0
fi
if [[ $# -ne 2 ]]; then
    echo "Usage: bash environnement/site.sh ACTION FICHIER" >&2
    exit 64
fi
if [[ -f "$1" ]]; then
    settings_arg="$1"
    action="$2"
else
    action="$1"
    settings_arg="$2"
fi
if [[ ! -f "$settings_arg" ]]; then
    echo "Fichier de paramètres introuvable." >&2
    exit 64
fi
settings="$(cd -- "$(dirname -- "$settings_arg")" && pwd)/$(basename -- "$settings_arg")"
compose=(docker compose --project-directory "$root" --env-file "$settings" -f environnement/services.yml)
async=(-f environnement/async.yml)
case "$action" in
    config) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet ;;
    build) "${compose[@]}" build site web ;;
    start) "${compose[@]}" up -d --wait --no-build site web ;;
    stop) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler stop ;;
    restart) "${compose[@]}" restart site web ;;
    status) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps ;;
    logs) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler logs --tail=100 ;;
    worker) "${compose[@]}" "${async[@]}" --profile worker up -d --no-build worker ;;
    scheduler) "${compose[@]}" "${async[@]}" --profile scheduler up -d --no-build scheduler ;;
    stop-worker) "${compose[@]}" "${async[@]}" --profile worker stop worker ;;
    stop-scheduler) "${compose[@]}" "${async[@]}" --profile scheduler stop scheduler ;;
    *) echo "Commande inconnue" >&2; exit 64 ;;
esac
