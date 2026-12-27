#!/usr/bin/env bash
# Synthetic CLI tests: no Docker daemon, application secrets or real data.
set -euo pipefail
# Les échecs synthétiques attendus ne doivent pas ajouter d'annotations aux
# sorties capturées ; le processus Task parent conserve son environnement CI.
unset GITHUB_ACTIONS
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
project="$fixture/project with spaces"
mkdir -p "$project/environnement/scripts" "$fixture/bin"
mkdir -p "$project/environnement/docs"
cp -R "$root/environnement/scripts/." "$project/environnement/scripts/"
cp "$root/environnement/docs/aide.txt" "$root/environnement/docs/aide-dev.txt" "$project/environnement/docs/"
cp "$root/docker-compose.yml" "$project/docker-compose.yml"
cp "$root/environnement/"*.yml "$project/environnement/"
cat > "$fixture/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
set -euo pipefail
hash=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
if [[ ${1:-} == inspect ]]; then
    if [[ ${MOCK_BADHASH:-0} == 1 ]]; then printf '%064d\n' 0; else printf '%s\n' "$hash"; fi
    exit 0
fi
if [[ ${1:-} == volume && ${2:-} == ls ]]; then printf '%s\n' "${MOCK_VENDOR_VOLUME:-}"; exit 0; fi
if [[ ${1:-} == ps && ${2:-} == -q ]]; then printf '%s\n' "${MOCK_VOLUME_USERS:-}"; exit 0; fi
case " $* " in
    *' config --hash site '*) printf 'site %s\n' "$hash"; exit 0 ;;
    *' config '*) printf 'name: synthetic\n'; exit 0 ;;
    *' ps -q site '*) printf '%064d\n' 1; exit 0 ;;
esac
printf '%s\0' "$@" > "$MOCK_ARGS"
printf '%s\n' "${JDGENEST_ENV:-}|${SITE_ENV:-}|${APP_ENV:-}" > "$MOCK_ENV"
printf 'sortie synthétique\n'
if [[ ${MOCK_READ_STDIN:-0} == 1 ]]; then
    IFS= read -r input || true
    printf 'entrée=%s\n' "$input"
fi
printf 'erreur synthétique\n' >&2
exit "${MOCK_STATUS:-0}"
DOCKER
chmod +x "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH"
export MOCK_ARGS="$fixture/args" MOCK_ENV="$fixture/env"
unset JDGENEST_ENV_FILE

assert_contains() {
    local expected=$1 item
    for item in "${actual[@]}"; do [[ $item != "$expected" ]] || return 0; done
    printf 'Argument absent : %s\n' "$expected" >&2
    exit 1
}

assert_artisan_args() {
    local i start=-1
    for ((i=0; i<${#actual[@]}; i++)); do
        if [[ ${actual[i]} == artisan && $i -ge 2 && ${actual[i-1]} == php ]]; then start=$((i+1)); break; fi
    done
    (( start >= 0 && ${#actual[@]} - start == $# )) || { echo 'Commande Artisan ou nombre d’arguments invalide.' >&2; exit 1; }
    for ((i=0; i<$#; i++)); do
        [[ ${actual[start+i]} == "${expected[i]}" ]] || { echo "Argument Artisan $i incorrect." >&2; exit 1; }
    done
}

printf 'SITE_ENV=local\nSECRET_MODE=env\nSTACK_NAME=synthetic\n' > "$project/.env"
selected="$fixture/session configuration.env"
explicit="$fixture/explicit configuration.env"
printf 'SITE_ENV=local\nSECRET_MODE=env\n' > "$selected"
printf 'SITE_ENV=local\nSECRET_MODE=env\n' > "$explicit"
export JDGENEST_ENV_FILE="$selected" MOCK_STATUS=0
bash "$project/environnement/scripts/artisan.sh" list > "$fixture/stdout" 2> "$fixture/stderr"
mapfile -d '' -t actual < "$MOCK_ARGS"
assert_contains "$selected"
bash "$project/environnement/scripts/artisan.sh" --env-file "$explicit" list > "$fixture/stdout" 2> "$fixture/stderr"
mapfile -d '' -t actual < "$MOCK_ARGS"
assert_contains "$explicit"
for item in "${actual[@]}"; do [[ $item != "$selected" ]] || { echo 'Fichier de session prioritaire sur le fichier explicite.' >&2; exit 1; }; done
if JDGENEST_ENV_FILE="$fixture/missing" bash "$project/environnement/scripts/artisan.sh" list > /dev/null 2>&1; then
    echo 'Fichier de session absent accepté.' >&2; exit 1
fi
unset JDGENEST_ENV_FILE
export MOCK_STATUS=37 JDGENEST_MAIL_SECRET=0
expected=(route:list '--path=espace et "guillemets"' '' '--format=json' '--' '-x')
set +e
bash "$project/environnement/scripts/artisan.sh" "${expected[@]}" > "$fixture/stdout" 2> "$fixture/stderr"
status=$?
set -e
[[ $status == 37 ]] || { echo 'Code de sortie Artisan non conservé.' >&2; exit 1; }
[[ $(cat "$fixture/stdout") == 'sortie synthétique' ]] || { echo 'Sortie standard altérée.' >&2; exit 1; }
[[ $(cat "$fixture/stderr") == 'erreur synthétique' ]] || { echo 'Sortie d’erreur altérée.' >&2; exit 1; }
[[ $(cat "$MOCK_ENV") == 'dev|local|local' ]] || { echo 'Profil DEV incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$MOCK_ARGS"
assert_contains "$project/docker-compose.yml"
assert_contains "$project/environnement/dev.yml"
assert_contains "$project/environnement/secrets-env.yml"
assert_contains "$project/.env"
assert_contains '-T'
assert_contains '--user'
assert_contains 'www-data'
assert_contains '--workdir'
assert_contains '/srv/site'
assert_contains site
assert_contains /usr/local/bin/site-start
assert_artisan_args "${expected[@]}"

# V?rifie le chemin Task en compl?ment du script direct, sans Docker réel.
if [[ ${JDGENEST_TEST_TASK:-0} == 1 ]]; then
    cp "$root/Taskfile.yml" "$project/Taskfile.yml"
    set +e
    "${TASK:-task}" --exit-code --dir "$project" artisan -- "${expected[@]}" > "$fixture/stdout" 2> "$fixture/stderr"
    status=$?
    set -e
    [[ $status == 37 ]] || { echo 'Code de sortie Artisan Task non conservé.' >&2; exit 1; }
    [[ $(cat "$fixture/stdout") == 'sortie synthétique' ]] || { echo 'Sortie Artisan Task altérée.' >&2; exit 1; }
    mapfile -d '' -t actual < "$MOCK_ARGS"
    assert_artisan_args "${expected[@]}"
fi

# Redirected stdin is passed through instead of being swallowed by the wrapper.
export MOCK_STATUS=0 MOCK_READ_STDIN=1
printf 'donnée synthétique\n' | bash "$project/environnement/scripts/artisan.sh" list > "$fixture/stdout" 2> "$fixture/stderr"
grep -Fxq 'entrée=donnée synthétique' "$fixture/stdout" || { echo 'Entrée standard perdue.' >&2; exit 1; }
unset MOCK_READ_STDIN

# Explicit production configuration, file secrets, SMTP and unchanged arguments.
settings="$fixture/config with spaces"
printf 'SITE_ENV=production\nSECRET_MODE=file\nSTACK_NAME=synthetic\n' > "$settings"
export MOCK_STATUS=0 JDGENEST_MAIL_SECRET=1
expected=(migrate:status '--database=synthetic connection' '--no-interaction')
bash "$project/environnement/scripts/artisan.sh" --env-file "$settings" "${expected[@]}" > "$fixture/stdout" 2> "$fixture/stderr"
[[ $(cat "$MOCK_ENV") == 'prod|production|production' ]] || { echo 'Profil PROD incorrect.' >&2; exit 1; }
mapfile -d '' -t actual < "$MOCK_ARGS"
assert_contains "$settings"
assert_contains "$project/environnement/prod.yml"
assert_contains "$project/environnement/secrets-file.yml"
assert_contains "$project/environnement/config/mail-secret-file.yml"
assert_contains '-T'
assert_artisan_args "${expected[@]}"
if [[ ${JDGENEST_TEST_TASK:-0} == 1 ]]; then
    export JDGENEST_ENV_FILE="$fixture/absent-session-config"
    "${TASK:-task}" --exit-code --dir "$project" artisan -- --env-file "$settings" "${expected[@]}" > "$fixture/stdout" 2> "$fixture/stderr"
    [[ $(cat "$MOCK_ENV") == 'prod|production|production' ]] || { echo 'Profil PROD Task incorrect.' >&2; exit 1; }
    mapfile -d '' -t actual < "$MOCK_ARGS"
    assert_contains "$settings"
    assert_contains "$project/environnement/prod.yml"
    assert_contains "$project/environnement/secrets-file.yml"
    assert_contains "$project/environnement/config/mail-secret-file.yml"
    assert_artisan_args "${expected[@]}"
    unset JDGENEST_ENV_FILE
fi

# A malformed profile must fail before invoking Docker.
printf 'SITE_ENV=local\nAPP_ENV=production\nSECRET_MODE=env\n' > "$settings"
rm -f -- "$MOCK_ARGS"
set +e
bash "$project/environnement/scripts/artisan.sh" --env-file "$settings" list > "$fixture/stdout" 2> "$fixture/stderr"
status=$?
set -e
[[ $status == 64 && ! -e $MOCK_ARGS ]] || { echo 'Profil contradictoire non rejeté.' >&2; exit 1; }

printf 'SITE_ENV=local\nSECRET_MODE=env\n' > "$settings"
rm -f -- "$MOCK_ARGS"
if MOCK_BADHASH=1 bash "$project/environnement/scripts/artisan.sh" --env-file "$settings" list > "$fixture/stdout" 2> "$fixture/stderr"; then echo 'Configuration divergente acceptée.' >&2; exit 1; fi
[[ ! -e $MOCK_ARGS ]] || { echo 'Artisan exécuté malgré une configuration divergente.' >&2; exit 1; }
if [[ ${JDGENEST_TEST_TASK:-0} == 1 ]]; then
    if MOCK_BADHASH=1 "${TASK:-task}" --exit-code --dir "$project" artisan -- --env-file "$settings" list > "$fixture/stdout" 2> "$fixture/stderr"; then echo 'Configuration divergente acceptée par Task.' >&2; exit 1; fi
    [[ ! -e $MOCK_ARGS ]] || { echo 'Artisan Task exécuté malgré une configuration divergente.' >&2; exit 1; }
fi

# Dynamic help and development tool commands use the selected profile.
printf 'SITE_ENV=local\nSECRET_MODE=env\n' > "$settings"
bash "$project/environnement/scripts/site.sh" help "$settings" > "$fixture/help"
grep -q 'node start' "$fixture/help"
grep -q 'composer version' "$fixture/help"
export MOCK_STATUS=0 JDGENEST_MAIL_SECRET=0
bash "$project/environnement/scripts/site.sh" node debug "$settings" > "$fixture/stdout" 2> "$fixture/stderr"
mapfile -d '' -t actual < "$MOCK_ARGS"
assert_contains node
assert_contains --service-ports
[[ ${actual[-1]} == *'--debug'* && ${actual[-1]} == *'--frozen-lockfile'* ]] || { echo 'Node debug incomplet.' >&2; exit 1; }
bash "$project/environnement/scripts/site.sh" composer version "$settings" > "$fixture/stdout" 2> "$fixture/stderr"
mapfile -d '' -t actual < "$MOCK_ARGS"
assert_contains composer
assert_contains --version
if [[ ${JDGENEST_TEST_TASK:-0} == 1 ]]; then
    export JDGENEST_ENV_FILE="$settings"
    "${TASK:-task}" --exit-code --dir "$project" node -- version > "$fixture/stdout" 2> "$fixture/stderr"
    mapfile -d '' -t actual < "$MOCK_ARGS"
    assert_contains node
    assert_contains "$settings"
    "${TASK:-task}" --exit-code --dir "$project" composer -- version > "$fixture/stdout" 2> "$fixture/stderr"
    mapfile -d '' -t actual < "$MOCK_ARGS"
    assert_contains composer
    assert_contains "$settings"
    unset JDGENEST_ENV_FILE
fi
export MOCK_VENDOR_VOLUME=synthetic_dev_vendor MOCK_VOLUME_USERS=synthetic_running
if bash "$project/environnement/scripts/site.sh" composer install "$settings" > "$fixture/stdout" 2> "$fixture/stderr"; then echo 'Composer accepté avec vendor utilisé.' >&2; exit 1; fi
grep -q 'volume vendor DEV est utilisé' "$fixture/stderr"
unset MOCK_VENDOR_VOLUME MOCK_VOLUME_USERS
printf 'SITE_ENV=production\nSECRET_MODE=file\n' > "$settings"
bash "$project/environnement/scripts/site.sh" help "$settings" > "$fixture/help"
if grep -q 'node start' "$fixture/help"; then echo 'Aide DEV affichée en production.' >&2; exit 1; fi
if bash "$project/environnement/scripts/site.sh" node version "$settings" > "$fixture/stdout" 2> "$fixture/stderr"; then echo 'Node accepté en production.' >&2; exit 1; fi
if [[ ${JDGENEST_TEST_TASK:-0} == 1 ]]; then
    if "${TASK:-task}" --exit-code --dir "$project" node -- version "$settings" > "$fixture/stdout" 2> "$fixture/stderr"; then echo 'Node Task accepté en production.' >&2; exit 1; fi
    if "${TASK:-task}" --exit-code --dir "$project" composer -- version "$settings" > "$fixture/stdout" 2> "$fixture/stderr"; then echo 'Composer Task accepté en production.' >&2; exit 1; fi
fi

# util-linux script allocates a pseudo-terminal even when the parent is piped.
if command -v script >/dev/null 2>&1 && script --version 2>/dev/null | grep -qi util-linux; then
    export MOCK_STATUS=0 JDGENEST_MAIL_SECRET=0
    printf -v command 'bash %q list' "$project/environnement/scripts/artisan.sh"
    script -q -e -c "$command" /dev/null < /dev/null > "$fixture/tty-output"
    mapfile -d '' -t actual < "$MOCK_ARGS"
    for item in "${actual[@]}"; do [[ $item != '-T' ]] || { echo 'TTY interactif désactivé.' >&2; exit 1; }; done
    echo 'TTY interactif vérifié.'
else
    echo 'TTY interactif non vérifié : util-linux script indisponible.'
fi
echo 'Artisan Bash : tests synthétiques réussis.'
