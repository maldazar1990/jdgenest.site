#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
mode=check
case ${1:-} in --fresh|--migration) mode=${1#--}; shift ;; esac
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
if command -v cygpath >/dev/null 2>&1 && [[ $secret_dir =~ ^[a-zA-Z]: ]]; then
    secret_dir=$(cygpath -u "$secret_dir")
fi
[[ $secret_dir = /* ]] || secret_dir="$root/$secret_dir"
if [[ $mode == fresh ]]; then
    # Creating a new key for an existing database would invalidate encrypted data.
    project="$("${compose[@]}" config | sed -n 's/^name: //p')"
    [[ $project =~ ^[a-z0-9][a-z0-9_-]*$ ]] || { echo 'Nom Compose non résolu.' >&2; exit 1; }
    existing_volumes=$(docker volume ls -q --filter "label=com.docker.compose.project=$project")
    if [[ -n $existing_volumes ]]; then
        echo 'Des volumes du projet existent déjà. Utiliser les secrets existants.' >&2; exit 1
    fi
    for name in database images storage; do
        if docker volume inspect "${project}_$name" >/dev/null 2>&1; then
            echo 'Un volume cible existe déjà.' >&2; exit 1
        fi
    done
    [[ ! -e "$secret_dir" && ! -L "$secret_dir" ]] || { echo 'Le dossier de secrets doit être nouveau.' >&2; exit 1; }
    command -v openssl >/dev/null || { echo 'OpenSSL est requis pour générer les secrets.' >&2; exit 1; }
    umask 077
    mkdir -m 700 -- "$secret_dir"
    (set -o noclobber; printf 'base64:' > "$secret_dir/app_key"; openssl rand -base64 32 >> "$secret_dir/app_key")
    for name in db_password db_root redis_password; do
        (set -o noclobber; openssl rand -hex 32 > "$secret_dir/$name")
    done
    # The container runs as www-data while the enclosing host directory is private.
    chmod 0444 "$secret_dir/app_key" "$secret_dir/db_password" "$secret_dir/db_root" "$secret_dir/redis_password"
    echo 'Secrets générés dans le nouveau dossier privé.'
elif [[ $mode == migration ]]; then
    echo 'Migration : fournir la clé Laravel originale et les fichiers de secrets requis avant de continuer.'
fi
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
