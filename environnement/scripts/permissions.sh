#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
if [[ ${1:-} == --task ]]; then
    shift
    task_windows=false
    if [[ ${1:-} == --windows-dev ]]; then task_windows=true; shift; fi
    [[ ${1:-} == fix ]] || { echo 'Usage : task permissions -- fix [--env-file FICHIER]' >&2; exit 64; }
    shift
    task_settings="$root/.env"
    if [[ ${1:-} == --env-file && $# -eq 2 ]]; then
        task_settings=$2; task_windows=false; shift 2
    elif [[ $# -eq 0 && -n ${JDGENEST_ENV_FILE:-} ]]; then
        task_settings=$JDGENEST_ENV_FILE; task_windows=false
    fi
    [[ $# -eq 0 ]] || { echo 'Usage : task permissions -- fix [--env-file FICHIER]' >&2; exit 64; }
    if $task_windows; then set -- --windows-dev "$task_settings"; else set -- "$task_settings"; fi
fi
windows_dev=false
if [[ ${1:-} == --windows-dev ]]; then windows_dev=true; shift; fi
[[ $# -eq 1 && -f $1 ]] || { echo 'Usage : jdgenest permissions fix [--env-file FICHIER]' >&2; exit 64; }
settings=$(cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")
project_root=$root
if command -v cygpath >/dev/null 2>&1; then
    settings=$(cygpath -w "$settings")
    project_root=$(cygpath -w "$root")
    export MSYS_NO_PATHCONV=1
fi
cd "$root"
compose=(docker compose --project-directory "$project_root")
if $windows_dev; then compose+=(--env-file environnement/config/dev.defaults); fi
compose+=(--env-file "$settings" -f docker-compose.yml)
if $windows_dev; then compose+=(-p jdgenest-dev -f environnement/dev.yml); fi
source "$root/environnement/scripts/secret-mode.sh"
compose+=(-f "$project_root/environnement/secrets-$secret_mode.yml")

project=$("${compose[@]}" config | sed -n 's/^name: //p')
[[ $project =~ ^[a-z0-9][a-z0-9_-]*$ ]] || { echo 'Projet Compose illisible.' >&2; exit 1; }
mapfile -t sites < <("${compose[@]}" ps -a -q site)
[[ ${#sites[@]} -eq 1 && ${sites[0]} =~ ^[a-f0-9]{12,64}$ ]] || {
    echo 'Un conteneur site existant et unique est requis pour identifier les volumes.' >&2; exit 1;
}
site=${sites[0]}
container_project=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' "$site")
[[ $container_project == "$project" ]] || { echo 'Projet du conteneur différent.' >&2; exit 1; }
image=$(docker inspect --format '{{.Image}}' "$site")
[[ $image =~ ^sha256:[a-f0-9]{64}$ ]] || { echo 'Image du site illisible.' >&2; exit 1; }

for kind in storage images; do
    destination=/srv/site/storage
    [[ $kind != images ]] || destination=/srv/site/public/images
    mount=$(docker inspect --format "{{range .Mounts}}{{if eq .Destination \"$destination\"}}{{.Type}} {{.Name}}{{end}}{{end}}" "$site")
    read -r type name extra <<< "$mount"
    [[ $type == volume && $name =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ && -z ${extra:-} ]] || {
        echo "Montage $kind non identifié ou bind : correction automatique refusée." >&2; exit 1;
    }
    info=$(docker volume inspect --format '{{.Driver}}|{{index .Labels "com.docker.compose.project"}}|{{index .Labels "com.docker.compose.volume"}}|{{json .Options}}|{{.CreatedAt}}' "$name")
    [[ $info == "local|$project|$kind|null|"* || $info == "local|$project|$kind|{}|"* ]] || {
        echo "Volume $kind externe, partagé ou non attribuable au projet : correction refusée." >&2; exit 1;
    }
    if [[ $kind == storage ]]; then storage=$name; storage_info=$info; else images=$name; images_info=$info; fi
done
[[ $storage != "$images" ]] || { echo 'Volumes identiques refusés.' >&2; exit 1; }

check_attached() {
    local name container owner service running attached current expected
    for name in "$storage" "$images"; do
        current=$(docker volume inspect --format '{{.Driver}}|{{index .Labels "com.docker.compose.project"}}|{{index .Labels "com.docker.compose.volume"}}|{{json .Options}}|{{.CreatedAt}}' "$name") || return 1
        if [[ $name == "$storage" ]]; then expected=$storage_info; else expected=$images_info; fi
        [[ $current == "$expected" ]] || { echo 'Volume remplacé ou modifié : correction refusée.' >&2; return 1; }
        running=$(docker ps -q --filter "volume=$name") || return 1
        [[ -z $running ]] || { echo 'Arrêter les services utilisant ces volumes avant la correction.' >&2; return 1; }
        attached=$(docker ps -a -q --filter "volume=$name") || return 1
        while IFS= read -r container; do
            [[ -n $container ]] || continue
            owner=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' "$container")
            service=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.service"}}' "$container")
            [[ $owner == "$project" && $service =~ ^(site|web|worker|scheduler)$ ]] || {
                echo 'Volume utilisé par un conteneur non reconnu : correction refusée.' >&2; return 1;
            }
        done <<< "$attached"
    done
}
run_helper() {
    docker run --rm -i --pull never --network none --read-only --security-opt no-new-privileges --cap-drop ALL --cap-add CHOWN --cap-add FOWNER --cap-add DAC_OVERRIDE \
        --user 0:0 --mount "type=volume,src=$storage,dst=/target/storage,volume-nocopy" \
        --mount "type=volume,src=$images,dst=/target/images,volume-nocopy" \
        --entrypoint sh "$image" -s -- "$1" < "$root/environnement/scripts/permissions-volume.sh"
}
check_attached
echo "Projet : $project ; volumes : $storage, $images"
echo 'Aperçu : seuls les répertoires listés seront modifiés, sans récursion.'
plan=$(run_helper preview)
printf '%s\n' "$plan"
echo 'Les fichiers existants ne seront pas corrigés ; public/images recevra o+rx.'
printf 'Saisir OUI pour appliquer ces changements : ' >&2
IFS= read -r answer || { echo 'Confirmation absente.' >&2; exit 1; }
[[ $answer == OUI ]] || { echo 'Annulé.' >&2; exit 1; }
check_attached
[[ $(run_helper preview) == "$plan" ]] || { echo 'Les permissions ont changé depuis l’aperçu : opération annulée.' >&2; exit 1; }
run_helper fix
echo 'Correction ciblée terminée. Reconstruire les images si nécessaire, puis relancer les contrôles.'
