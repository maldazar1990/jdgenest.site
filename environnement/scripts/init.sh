#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
if (( $# > 1 )); then echo 'Usage : init [fichier de configuration]' >&2; exit 64; fi
if (( $# == 1 )); then
    [[ -f "$1" ]] || { echo 'Fichier de configuration introuvable.' >&2; exit 1; }
    settings="$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")"
else
    settings="$root/.env"
fi
cd "$root"
if (( $# == 1 )); then
    :
elif [[ -e .env || -L .env ]]; then
    echo '.env existe déjà : conservé.'
else
    (set -o noclobber; umask 077; cat .env.example > .env)
    echo '.env créé depuis .env.example : adapter les paramètres.'
fi
if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
    echo 'Docker ou Docker Compose est indisponible.' >&2; exit 1
fi
if ! docker info --format '{{.OSType}}' >/dev/null 2>&1; then
    echo 'Le moteur Docker est inaccessible.' >&2; exit 1
fi
compose=(docker compose --project-directory "$root" --env-file "$settings" -f "$root/docker-compose.yml")
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
    compose+=(-f "$root/environnement/config/mail-secret.yml")
fi
if ! "${compose[@]}" config --quiet; then
    echo 'Configuration Compose invalide.' >&2; exit 1
fi
# Compose applique lui-même les règles de priorité et d’interpolation du .env.
secret_dir="$("${compose[@]}" config --environment | sed -n 's/^SECRET_DIR=//p')"
if [[ -z $secret_dir ]]; then
    echo 'SECRET_DIR est absent de la configuration.' >&2; exit 1
fi
[[ $secret_dir = /* ]] || secret_dir="$root/$secret_dir"
missing=0
files=(app_key db_password db_root redis_password)
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then files+=(mail_password); fi
for name in "${files[@]}"; do
    if [[ ! -f "$secret_dir/$name" || ! -s "$secret_dir/$name" || ! -r "$secret_dir/$name" ]]; then
        printf 'Secret absent, vide ou illisible : %s\n' "$name" >&2
        missing=1
    fi
done
if (( missing )); then exit 1; fi
echo 'Docker, configuration Compose et fichiers de secrets vérifiés. Vérifier séparément le schéma de base de données.'
