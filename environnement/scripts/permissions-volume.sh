#!/bin/sh
# Executed inside a short-lived container, with only two verified volumes mounted.
set -eu
action=${1:-preview}
case "$action" in preview|fix) ;; *) exit 64 ;; esac
paths='/target/storage
/target/storage/app
/target/storage/framework
/target/storage/framework/cache
/target/storage/framework/cache/data
/target/storage/framework/sessions
/target/storage/framework/views
/target/storage/logs
/target/images'

# Validate every parent as well as each target before changing any inode.
for path in $paths; do
    case "$path" in
        /target/storage|/target/images) ;;
        /target/storage/*) ;;
        *) echo 'Cible interdite.' >&2; exit 1 ;;
    esac
    [ -d "$path" ] && [ ! -L "$path" ] || {
        printf 'Répertoire absent ou lien symbolique refusé : %s\n' "$path" >&2
        exit 1
    }
    mode=$(stat -c '%a' "$path")
    case "$mode" in
        [0-7][0-7][0-7][0-7]*) printf 'Bits spéciaux détectés : %s ; correction refusée.\n' "$path" >&2; exit 1 ;;
    esac
    numeric=$((0$mode))
    required=448 # u+rwx
    [ "$path" != /target/images ] || required=$((required | 5)) # o+rx
    if [ $((numeric | required)) -eq 511 ]; then
        printf 'La correction conduirait à 777 : %s ; correction refusée.\n' "$path" >&2
        exit 1
    fi
done

for path in $paths; do
    current=$(stat -c '%u:%g mode=%a' "$path")
    owner=$(stat -c '%u:%g' "$path")
    mode=$(stat -c '%a' "$path")
    numeric=$((0$mode))
    required=448
    [ "$path" != /target/images ] || required=$((required | 5))
    if [ "$owner" = 33:33 ] && [ $((numeric & required)) -eq "$required" ]; then
        printf '%s : %s -> déjà conforme, aucun changement\n' "$path" "$current"
    elif [ "$path" = /target/images ]; then
        printf '%s : %s -> propriétaire 33:33, ajouter u+rwx,o+rx\n' "$path" "$current"
    else
        printf '%s : %s -> propriétaire 33:33, ajouter u+rwx\n' "$path" "$current"
    fi
done
if [ "$action" = fix ]; then
    for path in $paths; do
        owner=$(stat -c '%u:%g' "$path")
        mode=$(stat -c '%a' "$path")
        numeric=$((0$mode))
        required=448
        [ "$path" != /target/images ] || required=$((required | 5))
        [ "$owner" = 33:33 ] || chown 33:33 "$path"
        if [ $((numeric & required)) -ne "$required" ]; then
            if [ "$path" = /target/images ]; then chmod u+rwx,o+rx "$path"; else chmod u+rwx "$path"; fi
        fi
    done
fi
