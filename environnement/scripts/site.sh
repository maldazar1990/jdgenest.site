#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
if [[ ${1:-} == help || ${1:-} == --help || ${1:-} == -h ]]; then
    cat "$root/environnement/docs/aide.txt"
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
cd "$root"
compose=(docker compose --project-directory "$root" --env-file "$settings" -f docker-compose.yml)
async=(-f environnement/async.yml)
if [[ ${JDGENEST_MAIL_SECRET:-0} == 1 ]]; then
    compose+=(-f environnement/config/mail-secret.yml)
    async+=(-f environnement/config/mail-secret-async.yml)
fi
case "$action" in
    config) "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet ;;
    doctor)
        bash "$root/environnement/scripts/init.sh" "$settings"
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        "${compose[@]}" ps
        "${compose[@]}" exec -T site sh /usr/local/bin/site-start php /srv/site/health.php
        "${compose[@]}" exec -T web wget -qO /dev/null http://127.0.0.1:8080/fpm-ping
        echo 'Laravel, PHP-FPM, MariaDB, Redis et Nginx répondent.' ;;
    apply)
        bash "$root/environnement/scripts/init.sh" "$settings"
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        running="$("${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps --status running --services)"
        "${compose[@]}" up -d --wait --no-build site web
        for service in worker scheduler; do
            if grep -qx "$service" <<< "$running"; then
                "${compose[@]}" "${async[@]}" --profile "$service" up -d --no-build "$service"
            fi
        done ;;
    build) "${compose[@]}" build site web ;;
    install)
        bash "$root/environnement/init.sh" "$settings"
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        "${compose[@]}" build site web
        "${compose[@]}" up -d --wait --no-build site web
        printf '%s\n' 'Installation des services terminée. Aucune migration de base de données n’a été exécutée.' ;;
    start) "${compose[@]}" up -d --wait --no-build site web ;;
    update)
        git symbolic-ref --quiet HEAD >/dev/null || { echo 'Une branche Git active est requise.' >&2; exit 1; }
        changes=$(git status --porcelain --untracked-files=all) || { echo 'État Git illisible.' >&2; exit 1; }
        [[ -z $changes ]] || { echo 'Le dépôt contient des modifications : mise à jour annulée.' >&2; exit 1; }
        git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' >/dev/null || { echo 'Aucune branche distante suivie.' >&2; exit 1; }
        before=$(git rev-parse HEAD)
        git fetch
        git merge --ff-only '@{upstream}'
        after=$(git rev-parse HEAD)
        if [[ $before != "$after" ]]; then
            exec bash "$root/environnement/scripts/site.sh" update "$settings"
        fi
        "${compose[@]}" "${async[@]}" --profile worker --profile scheduler config --quiet
        running="$("${compose[@]}" "${async[@]}" --profile worker --profile scheduler ps --status running --services)"
        printf '%s\n' 'Vérifier les migrations et la sauvegarde avant la mise à jour ; aucune migration automatique.'
        if printf '%s\n' "$running" | grep -Eq '^(worker|scheduler)$'; then
            printf '%s\n' 'Un worker ou scheduler est actif : il ne sera pas recréé automatiquement.'
        fi
        "${compose[@]}" pull db redis
        "${compose[@]}" build --pull --no-cache site web
        "${compose[@]}" up -d --wait --no-build site web
        printf '%s\n' 'Mise à jour du site terminée. Vérifier les migrations et redémarrer séparément les tâches actives après revue.' ;;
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
