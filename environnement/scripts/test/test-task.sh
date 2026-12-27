#!/usr/bin/env bash
# Les erreurs attendues des tâches synthétiques ne doivent pas émettre
# d'annotations GitHub dans les flux comparés. Le Task parent conserve CI.
unset GITHUB_ACTIONS
if [[ ${OSTYPE:-} == msys* || ${OSTYPE:-} == cygwin* ]]; then
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/project/environnement/scripts"
cp "$root/Taskfile.yml" "$fixture/project/Taskfile.yml"
cat > "$fixture/project/environnement/scripts/site.sh" <<'EOF'
#!/usr/bin/env bash
printf '%s\0' "$@" > "$CAPTURE"
printf '%s' "${JDGENEST_ENV_FILE:-}" > "$CAPTURE.env"
exit 37
EOF
export CAPTURE="$fixture/capture" JDGENEST_ENV_FILE="$(cygpath -m "$fixture")/config session.env"
for action in doctor install start apply update rollback restart worker scheduler node composer; do
    args=()
    case "$action" in
        update) args=(--check) ;;
        rollback) args=(--confirm-compatible) ;;
        node|composer) args=(version) ;;
    esac
    status=0
    "${TASK:-task}" --exit-code --dir "$fixture/project" "$action" -- "${args[@]}" > /dev/null 2>&1 || status=$?
    [[ $status == 37 ]] || { echo "Code de sortie incorrect : $action" >&2; exit 1; }
    mapfile -d '' -t actual < "$CAPTURE"
    expected=(--windows-dev "$action" "${args[@]}")
    [[ ${#actual[@]} == ${#expected[@]} ]] || { echo "Nombre d'arguments incorrect : $action" >&2; exit 1; }
    for ((i=0; i<${#expected[@]}; i++)); do [[ ${actual[i]} == "${expected[i]}" ]] || exit 1; done
    [[ $(<"$CAPTURE.env") == "$JDGENEST_ENV_FILE" ]] || { echo 'Configuration de session perdue.' >&2; exit 1; }
done
cp "$fixture/project/environnement/scripts/site.sh" "$fixture/project/environnement/scripts/artisan.sh"
args=('demo:command' '' 'deux mots' 'guillemet "interne"' 'texte accentué' '$(echo interdit)' '--' '-x')
status=0
"${TASK:-task}" --exit-code --dir "$fixture/project" artisan -- "${args[@]}" > /dev/null 2>&1 || status=$?
[[ $status == 37 ]] || { echo 'Code de sortie Artisan incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$CAPTURE"
expected=(--windows-dev "${args[@]}")
[[ ${#actual[@]} == ${#expected[@]} ]] || { echo 'Nombre d’arguments Artisan incorrect.' >&2; exit 1; }
for ((i=0; i<${#expected[@]}; i++)); do
    [[ ${actual[i]} == "${expected[i]}" ]] || { echo "Argument Artisan incorrect : $i" >&2; exit 1; }
done
# Exécuter les tâches Compose avec un Docker simulé et une configuration explicite.
cp "$root/environnement/scripts/compose-context.sh" "$root/environnement/scripts/secret-mode.sh" "$fixture/project/environnement/scripts/"
mkdir -p "$fixture/project/environnement/config" "$fixture/bin"
touch "$fixture/project/environnement/dev.yml" "$fixture/project/environnement/prod.yml"
printf 'SITE_ENV=local\nSECRET_MODE=env\n' > "$fixture/dev.env"
printf 'SITE_ENV=production\nSECRET_MODE=file\n' > "$fixture/prod.env"
cat > "$fixture/bin/docker" <<'EOF'
#!/usr/bin/env bash
printf '%s\0' "$@" > "$CAPTURE"
exit 37
EOF
chmod +x "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH"
unset JDGENEST_ENV_FILE JDGENEST_DEV_VENDOR JDGENEST_MAIL_SECRET || true
for profile in dev prod; do
    config=$(cygpath -m "$fixture/$profile.env")
    for action in config status logs stop stop-worker stop-scheduler; do
        rm -f -- "$CAPTURE"
        status=0
        "${TASK:-task}" --exit-code --dir "$fixture/project" "$action" -- "$config" > /dev/null 2>&1 || status=$?
        [[ $status == 37 && -f $CAPTURE ]] || { echo "Compose non appelé : $profile/$action." >&2; exit 1; }
        mapfile -d '' -t actual < "$CAPTURE"
        case $action in
            config) tail_expected=(--profile worker --profile scheduler config --quiet) ;;
            status) tail_expected=(--profile worker --profile scheduler ps) ;;
            logs) tail_expected=(--profile worker --profile scheduler logs --tail=100) ;;
            stop) tail_expected=(--profile worker --profile scheduler stop) ;;
            stop-worker) tail_expected=(--profile worker stop worker) ;;
            stop-scheduler) tail_expected=(--profile scheduler stop scheduler) ;;
        esac
        offset=$((${#actual[@]} - ${#tail_expected[@]}))
        (( offset >= 0 )) || exit 1
        for ((i=0; i<${#tail_expected[@]}; i++)); do
            [[ ${actual[offset+i]} == "${tail_expected[i]}" ]] || { echo "Opération Compose incorrecte : $action." >&2; exit 1; }
        done
        [[ " ${actual[*]} " == *" environnement/$profile.yml "* ]] || { echo 'Profil Compose incorrect.' >&2; exit 1; }
        if [[ $profile == dev ]]; then secret=env; else secret=file; fi
        [[ " ${actual[*]} " == *" environnement/secrets-$secret.yml "* ]] || { echo 'Mode de secrets incorrect.' >&2; exit 1; }
        found_config=0
        expected_config=$(cygpath -w "$config")
        for item in "${actual[@]}"; do [[ $item != "$expected_config" ]] || found_config=1; done
        (( found_config )) || { echo 'Configuration explicite ignorée.' >&2; exit 1; }
    done
done
export JDGENEST_ENV_FILE="$(cygpath -m "$fixture/prod.env")"
rm -f -- "$CAPTURE"
if "${TASK:-task}" --exit-code --dir "$fixture/project" status -- "$(cygpath -m "$fixture/missing.env")" > /dev/null 2>&1; then
    echo 'Configuration explicite absente acceptée.' >&2; exit 1
fi
[[ ! -e $CAPTURE ]] || { echo 'Docker appelé avec une configuration absente.' >&2; exit 1; }
echo 'Task Windows Bash : tests synthétiques réussis.'
exit 0
fi
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
fixture=$(mktemp -d "${TMPDIR:-/tmp}/jdgenest-task-test.XXXXXXXX")
trap 'rm -rf -- "$fixture"' EXIT
project="$fixture/projet accentué avec espaces"
mkdir -p -- "$project"
cp -- "$root/Taskfile.yml" "$project/Taskfile.yml"
mkdir -p "$project/environnement/scripts"
cat > "$project/environnement/scripts/artisan.sh" <<'EOF'
#!/usr/bin/env bash
printf '%s\0' artisan "$@"
exit 37
EOF
args=('demo:command' '' '--option=deux mots' 'texte accentué' 'guillemet "interne"' 'literal $variable' '$(echo unsafe)' '--' '-x')
status=0
"${TASK:-task}" --exit-code --dir "$project" artisan -- "${args[@]}" > "$fixture/result" 2> "$fixture/errors" || status=$?
[[ $status == 37 ]] || { echo 'Code de sortie incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$fixture/result"
expected=(artisan "${args[@]}")
[[ ${#actual[@]} == ${#expected[@]} ]] || { echo 'Nombre d’arguments incorrect.' >&2; exit 1; }
for ((i=0; i<${#expected[@]}; i++)); do
    [[ ${actual[i]} == "${expected[i]}" ]] || { echo "Argument $i incorrect." >&2; exit 1; }
done

# Les opérations d'archives ne passent pas par le lanceur général.
cat > "$project/environnement/scripts/backup.sh" <<'EOF'
#!/usr/bin/env bash
printf '%s\0' "$@"
exit 37
EOF
status=0
"${TASK:-task}" --exit-code --dir "$project" backup -- --env-file "$fixture/config avec espaces" --db "$fixture/backup accentué" > "$fixture/result" 2> "$fixture/errors" || status=$?
[[ $status == 37 ]] || { echo 'Code backup incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$fixture/result"
expected=(--task --env-file "$fixture/config avec espaces" --db "$fixture/backup accentué")
[[ ${#actual[@]} == ${#expected[@]} ]] || { echo 'Nombre d’arguments backup incorrect.' >&2; exit 1; }
for ((i=0; i<${#expected[@]}; i++)); do
    [[ ${actual[i]} == "${expected[i]}" ]] || { echo "Argument backup $i incorrect." >&2; exit 1; }
done
cp "$project/environnement/scripts/backup.sh" "$project/environnement/scripts/restore-isolated.sh"
status=0
"${TASK:-task}" --exit-code --dir "$project" restore -- --env-file "$fixture/config avec espaces" --files "$fixture/archives" > "$fixture/result" 2> "$fixture/errors" || status=$?
[[ $status == 37 ]] || { echo 'Code restore incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$fixture/result"
expected=(--task --env-file "$fixture/config avec espaces" --files "$fixture/archives")
[[ ${#actual[@]} == ${#expected[@]} ]] || { echo 'Nombre d’arguments restore incorrect.' >&2; exit 1; }
for ((i=0; i<${#expected[@]}; i++)); do
    [[ ${actual[i]} == "${expected[i]}" ]] || { echo "Argument restore $i incorrect." >&2; exit 1; }
done
cp "$project/environnement/scripts/backup.sh" "$project/environnement/scripts/permissions.sh"
cp "$project/environnement/scripts/backup.sh" "$project/environnement/scripts/migrate-legacy.sh"
status=0
"${TASK:-task}" --exit-code --dir "$project" permissions -- fix --env-file "$fixture/config avec espaces" > "$fixture/result" 2> "$fixture/errors" || status=$?
[[ $status == 37 ]] || { echo 'Code permissions incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$fixture/result"
expected=(--task fix --env-file "$fixture/config avec espaces")
[[ ${#actual[@]} == ${#expected[@]} ]] || exit 1
for ((i=0; i<${#expected[@]}; i++)); do [[ ${actual[i]} == "${expected[i]}" ]] || exit 1; done
status=0
"${TASK:-task}" --exit-code --dir "$project" migrate-legacy -- --env-file "$fixture/config avec espaces" file.sql images storage "$fixture/archive" > "$fixture/result" 2> "$fixture/errors" || status=$?
[[ $status == 37 ]] || { echo 'Code migrate-legacy incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$fixture/result"
expected=(--task --env-file "$fixture/config avec espaces" file.sql images storage "$fixture/archive")
[[ ${#actual[@]} == ${#expected[@]} ]] || exit 1
for ((i=0; i<${#expected[@]}; i++)); do [[ ${actual[i]} == "${expected[i]}" ]] || exit 1; done

# La sélection et les garde-fous sont vérifiés sans appeler Docker.
(
    source "$root/environnement/scripts/storage-common.sh"
    root=$project
    touch "$project/.env" "$fixture/session.env" "$fixture/explicit.env"
    unset JDGENEST_ENV_FILE
    archive_task_args --windows-dev --db "$fixture/archive"
    [[ ${archive_args[*]} == "--windows-dev --db $project/.env $fixture/archive" ]]
    export JDGENEST_ENV_FILE="$fixture/session.env"
    archive_task_args --windows-dev "$fixture/archive"
    [[ ${#archive_args[@]} == 3 && ${archive_args[0]} == --all && ${archive_args[1]} == "$fixture/session.env" ]]
    archive_task_args --windows-dev --env-file "$fixture/explicit.env" --files "$fixture/archive"
    [[ ${#archive_args[@]} == 3 && ${archive_args[0]} == --files && ${archive_args[1]} == "$fixture/explicit.env" ]]
    if archive_task_args --env-file "$fixture/absent" "$fixture/archive" 2>/dev/null; then exit 1; fi
    if archive_task_args --env-file "$fixture/explicit.env" --unknown "$fixture/archive" 2>/dev/null; then exit 1; fi
)

# Sauvegarde SQL synthétique avec Docker simulé ; aucun volume n'est monté.
(
    cp "$root/environnement/scripts/backup.sh" "$root/environnement/scripts/storage-common.sh" "$root/environnement/scripts/secret-mode.sh" "$project/environnement/scripts/"
    mkdir -p "$fixture/bin"
    cat > "$fixture/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
printf '%s\n' 'synthetic database'
DOCKER
    chmod +x "$fixture/bin/docker"
    export PATH="$fixture/bin:$PATH"
    unset JDGENEST_ENV_FILE JDGENEST_BACKUP_MOUNT JDGENEST_BACKUP_UUID
    printf 'SECRET_MODE=env\n' > "$fixture/backup-settings.env"
    "${TASK:-task}" --exit-code --dir "$project" backup -- --env-file "$fixture/backup-settings.env" --db "$fixture/synthetic-archive" > "$fixture/backup-output"
    [[ $(gzip -dc "$fixture/synthetic-archive/database.sql.gz") == 'synthetic database' ]]
    (cd "$fixture/synthetic-archive" && sha256sum -c --status SHA256SUMS)
    if "${TASK:-task}" --exit-code --dir "$project" backup -- --env-file "$fixture/backup-settings.env" --db "$fixture/synthetic-archive" > /dev/null 2>&1; then
        echo 'Un dossier de sauvegarde existant a été accepté.' >&2; exit 1
    fi
    cp "$root/environnement/scripts/restore-isolated.sh" "$project/environnement/scripts/restore-isolated.sh"
    mkdir "$fixture/corrupt-archive"
    printf 'invalid checksum\n' > "$fixture/corrupt-archive/SHA256SUMS"
    cat > "$fixture/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
touch "$JDG_RESTORE_DOCKER_CALLED"
exit 1
DOCKER
    chmod +x "$fixture/bin/docker"
    export JDG_RESTORE_DOCKER_CALLED="$fixture/restore-docker-called"
    if "${TASK:-task}" --exit-code --dir "$project" restore -- --env-file "$fixture/backup-settings.env" --db "$fixture/corrupt-archive" > /dev/null 2>&1; then
        echo 'Une archive corrompue a été acceptée.' >&2; exit 1
    fi
    [[ ! -e $JDG_RESTORE_DOCKER_CALLED ]] || { echo 'Docker appelé avant la validation de l’archive.' >&2; exit 1; }
    cp "$root/environnement/scripts/permissions.sh" "$root/environnement/scripts/migrate-legacy.sh" "$project/environnement/scripts/"
    if "${TASK:-task}" --exit-code --dir "$project" permissions -- fix --env-file "$fixture/absent.env" > /dev/null 2>&1; then
        echo 'Une configuration absente a été acceptée pour permissions.' >&2; exit 1
    fi
    if "${TASK:-task}" --exit-code --dir "$project" migrate-legacy -- --env-file "$fixture/backup-settings.env" "$fixture/absent.sql" "$fixture" "$fixture" "$fixture/migration-output" > /dev/null 2>&1; then
        echo 'Une source de migration absente a été acceptée.' >&2; exit 1
    fi
    [[ ! -e $JDG_RESTORE_DOCKER_CALLED && ! -e $fixture/migration-output ]] || { echo 'Effet inattendu avant validation.' >&2; exit 1; }
)

# L'initialisation est exécutée directement, sans lanceur général.
mkdir -p "$project/environnement/scripts" "$project/environnement/docs"
cp "$root/environnement/scripts/init.sh" "$project/environnement/scripts/init.sh"
cp "$root/environnement/docs/init.txt" "$project/environnement/docs/init.txt"
export JDGENEST_ENV_FILE="$fixture/absent config"
"${TASK:-task}" --exit-code --dir "$project" init -- --help > "$fixture/help"
grep -q 'INITIALISATION' "$fixture/help"
status=0
"${TASK:-task}" --exit-code --dir "$project" init > "$fixture/output" 2> "$fixture/errors" || status=$?
[[ $status != 0 ]] && grep -q 'Configuration introuvable' "$fixture/errors" || { echo 'Configuration de session sans arguments ignorée.' >&2; exit 1; }
status=0
"${TASK:-task}" --exit-code --dir "$project" init -- --check > "$fixture/output" 2> "$fixture/errors" || status=$?
[[ $status != 0 ]] && grep -q 'Configuration introuvable' "$fixture/errors" || { echo 'Configuration de session absente acceptée.' >&2; exit 1; }
printf 'SITE_ENV=synthetic-invalid\n' > "$fixture/explicit config"
status=0
"${TASK:-task}" --exit-code --dir "$project" init -- --check "$fixture/explicit config" > "$fixture/output" 2> "$fixture/errors" || status=$?
[[ $status != 0 ]] && grep -q 'SITE_ENV invalide' "$fixture/errors" || { echo 'Priorité de la configuration explicite incorrecte.' >&2; exit 1; }
status=0
"${TASK:-task}" --exit-code --dir "$project" init -- --from-dir "$fixture" > "$fixture/output" 2> "$fixture/errors" || status=$?
[[ $status != 0 ]] && grep -q 'Configuration introuvable' "$fixture/errors" || { echo 'Configuration de session ignorée pour --from-dir.' >&2; exit 1; }
cat > "$project/environnement/scripts/import-laravel-env.sh" <<'EOF'
#!/usr/bin/env bash
[[ $# == 3 ]] || exit 1
printf 'import synthétique\n'
EOF
touch "$fixture/laravel.env"
"${TASK:-task}" --exit-code --dir "$project" init -- --import-laravel "$fixture/laravel.env" > "$fixture/output"
grep -q 'import synthétique' "$fixture/output" || { echo 'Import Laravel non transmis.' >&2; exit 1; }
unset JDGENEST_ENV_FILE

# Mise à jour en mode vérification : Git est simulé et Docker ne doit pas être appelé.
(
    cp "$root/environnement/scripts/site.sh" "$root/environnement/scripts/release.sh" "$root/environnement/scripts/secret-mode.sh" "$root/environnement/scripts/compose-context.sh" "$project/environnement/scripts/"
    touch "$project/environnement/dev.yml" "$project/environnement/prod.yml"
    mkdir -p "$fixture/mock-git-dir" "$fixture/bin"
    cat > "$fixture/bin/git" <<'GIT'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$JDG_GIT_LOG"
if [[ $1 == rev-parse && ${2:-} == --absolute-git-dir ]]; then printf '%s\n' "$JDG_GIT_DIR"
elif [[ $1 == rev-parse ]]; then printf '%040d\n' 1
fi
GIT
    cat > "$fixture/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
touch "$JDG_RESTORE_DOCKER_CALLED"
exit 1
DOCKER
    chmod +x "$fixture/bin/git" "$fixture/bin/docker"
    export PATH="$fixture/bin:$PATH" JDG_GIT_DIR="$fixture/mock-git-dir" JDG_GIT_LOG="$fixture/git-log" JDG_RESTORE_DOCKER_CALLED="$fixture/update-docker-called"
    printf 'SITE_ENV=local\nSECRET_MODE=env\n' > "$fixture/session-update.env"
    printf 'SITE_ENV=production\nSECRET_MODE=env\n' > "$fixture/explicit-update.env"
    export JDGENEST_ENV_FILE="$fixture/session-update.env"
    "${TASK:-task}" --exit-code --dir "$project" update -- --check > "$fixture/output" 2> "$fixture/errors"
    grep -q 'Environnement : dev' "$fixture/errors"
    "${TASK:-task}" --exit-code --dir "$project" update -- --check "$fixture/explicit-update.env" > "$fixture/output" 2> "$fixture/errors"
    grep -q 'Environnement : prod' "$fixture/errors"
    [[ ! -e $JDG_RESTORE_DOCKER_CALLED ]] || { echo 'Docker appelé par update --check.' >&2; exit 1; }
    if grep -q '^merge ' "$JDG_GIT_LOG"; then echo 'Fusion appelée par update --check.' >&2; exit 1; fi
)

# Vérifier les arguments Compose attendus et le code de retour sans Docker réel.
(
    cat > "$fixture/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
printf '%s\0' "$@" > "$JDG_COMPOSE_CAPTURE"
exit 37
DOCKER
    chmod +x "$fixture/bin/docker"
    export PATH="$fixture/bin:$PATH" JDGENEST_MAIL_SECRET=1
    # Des variables homonymes ne doivent pas modifier l'opération Compose.
    export ACTION=install OPERATION=up EXTRA=--force-recreate COMPOSE_PROFILE=worker TARGET=worker
    unset JDGENEST_ENV_FILE JDGENEST_DEV_VENDOR
    for profile in dev prod; do
        config="$fixture/$profile-context.env"
        if [[ $profile == dev ]]; then env_value=local; else env_value=production; fi
        for secret_mode in env file; do
            printf 'SITE_ENV=%s\nSECRET_MODE=%s\n' "$env_value" "$secret_mode" > "$config"
            for vendor in 0 1; do
                [[ $profile != prod || $vendor == 0 ]] || continue
                export JDGENEST_DEV_VENDOR=$vendor
                for action in config status logs stop stop-worker stop-scheduler; do
                    export JDG_COMPOSE_CAPTURE="$fixture/compose-after"
                    new_status=0
                    "${TASK:-task}" --exit-code --dir "$project" "$action" -- "$config" > "$fixture/new-out" 2> "$fixture/new-err" || new_status=$?
                    [[ $new_status == 37 ]] || { echo "Code Compose incorrect : $profile/$secret_mode/$vendor/$action." >&2; exit 1; }
                    expected=(compose --project-directory "$project" --env-file "$config" -f docker-compose.yml -f "$project/environnement/$profile.yml" -f "$project/environnement/secrets-$secret_mode.yml" -f "environnement/config/mail-secret-$secret_mode.yml" -f environnement/async.yml)
                    if [[ $profile == dev ]]; then expected+=(-f environnement/async-dev.yml); fi
                    expected+=(-f environnement/config/mail-secret-async.yml)
                    if [[ $vendor == 1 ]]; then expected+=(-f environnement/dev-vendor.yml); fi
                    case $action in
                        config) expected+=(--profile worker --profile scheduler config --quiet) ;;
                        status) expected+=(--profile worker --profile scheduler ps) ;;
                        logs) expected+=(--profile worker --profile scheduler logs --tail=100) ;;
                        stop) expected+=(--profile worker --profile scheduler stop) ;;
                        stop-worker) expected+=(--profile worker stop worker) ;;
                        stop-scheduler) expected+=(--profile scheduler stop scheduler) ;;
                    esac
                    printf '%s\0' "${expected[@]}" > "$fixture/expected-compose"
                    cmp "$fixture/expected-compose" "$fixture/compose-after" || { echo "Arguments Compose incorrects : $profile/$secret_mode/$vendor/$action." >&2; exit 1; }
                done
            done
        done
    done
    export JDGENEST_DEV_VENDOR=1 JDG_COMPOSE_CAPTURE="$fixture/forbidden-compose"
    rm -f -- "$JDG_COMPOSE_CAPTURE"
    if "${TASK:-task}" --exit-code --dir "$project" status -- "$fixture/prod-context.env" > /dev/null 2>&1; then echo 'Vendor DEV accepté en production.' >&2; exit 1; fi
    [[ ! -e $JDG_COMPOSE_CAPTURE ]] || { echo 'Docker appelé malgré le profil invalide.' >&2; exit 1; }
    unset JDGENEST_DEV_VENDOR
    printf 'SITE_ENV=local\nAPP_ENV=production\nSECRET_MODE=env\n' > "$fixture/conflicting-context.env"
    if "${TASK:-task}" --exit-code --dir "$project" status -- "$fixture/conflicting-context.env" > /dev/null 2>&1; then echo 'Profils contradictoires acceptés.' >&2; exit 1; fi
    [[ ! -e $JDG_COMPOSE_CAPTURE ]] || { echo 'Docker appelé malgré des profils contradictoires.' >&2; exit 1; }
    export JDGENEST_ENV_FILE="$fixture/prod-context.env"
    rm -f -- "$JDG_COMPOSE_CAPTURE"
    if "${TASK:-task}" --exit-code --dir "$project" status -- '' > /dev/null 2>&1; then echo 'Configuration explicite vide acceptée.' >&2; exit 1; fi
    [[ ! -e $JDG_COMPOSE_CAPTURE ]] || { echo 'Configuration explicite vide ignorée.' >&2; exit 1; }
    export JDG_COMPOSE_CAPTURE="$fixture/explicit-compose"
    status=0
    "${TASK:-task}" --exit-code --dir "$project" status -- "$fixture/dev-context.env" > /dev/null 2>&1 || status=$?
    [[ $status == 37 && -f $JDG_COMPOSE_CAPTURE ]] || { echo 'Priorité de la configuration explicite incorrecte.' >&2; exit 1; }
    mapfile -d '' -t context_args < "$JDG_COMPOSE_CAPTURE"
    [[ " ${context_args[*]} " == *" $fixture/dev-context.env "* ]] || { echo 'Configuration de session utilisée à la place du fichier explicite.' >&2; exit 1; }
    status=0
    "${TASK:-task}" --exit-code --dir "$project" status OPERATION=up EXTRA=--force-recreate -- "$fixture/dev-context.env" > /dev/null 2>&1 || status=$?
    [[ $status == 37 ]] || { echo 'Code Compose modifié par des variables Task.' >&2; exit 1; }
    mapfile -d '' -t context_args < "$JDG_COMPOSE_CAPTURE"
    [[ " ${context_args[*]} " == *' ps '* && " ${context_args[*]} " != *' up '* && " ${context_args[*]} " != *' --force-recreate '* ]] || { echo 'Opération Compose modifiée par des variables Task.' >&2; exit 1; }
)
echo 'Tests Task synthétiques : OK.'
