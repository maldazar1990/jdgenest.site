#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
project="$fixture/project"
mkdir -p "$project/environnement/scripts" "$project/environnement/config" "$fixture/bin"
for script in site.sh compose-context.sh secret-mode.sh storage-common.sh; do
    cp "$root/environnement/scripts/$script" "$project/environnement/scripts/"
done
printf 'SITE_ENV=local\n' > "$project/environnement/config/dev.defaults"
printf 'SITE_ENV=production\n' > "$fixture/production.env"
touch "$project/environnement/dev.yml" "$project/environnement/prod.yml"
cat > "$project/environnement/scripts/init.sh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_INIT_CALLS"
exit "${MOCK_INIT_STATUS:-0}"
EOF
cat > "$project/environnement/scripts/release.sh" <<'EOF'
release_main() { printf '%s\n' "$action $option" >> "$MOCK_RELEASE_CALLS"; }
EOF
cat > "$fixture/bin/docker" <<'EOF'
#!/usr/bin/env bash
if [[ ${1:-} == context && ${2:-} == show ]]; then printf '%s\n' "${MOCK_CONTEXT:-desktop-linux}"; exit; fi
printf '%s\n' "$*" >> "$MOCK_DOCKER_CALLS"
EOF
chmod +x "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH" MOCK_DOCKER_CALLS="$fixture/docker.log" MOCK_INIT_CALLS="$fixture/init.log" MOCK_RELEASE_CALLS="$fixture/release.log"
unset JDGENEST_ENV_FILE DOCKER_HOST JDGENEST_DEV_VENDOR || true
for action in worker scheduler restart; do
    : > "$MOCK_DOCKER_CALLS"
    bash "$project/environnement/scripts/site.sh" --windows-dev "$action"
    if [[ $action == restart ]]; then
        grep -Fq 'restart site web' "$MOCK_DOCKER_CALLS"
    else
        grep -Fq -- "--profile $action up -d --no-build --pull never --no-deps $action" "$MOCK_DOCKER_CALLS"
    fi
done
: > "$MOCK_DOCKER_CALLS"
if MOCK_CONTEXT=remote bash "$project/environnement/scripts/site.sh" --windows-dev worker; then
    echo 'Contexte Docker distant accepté pour le développement local.' >&2; exit 1
fi
[[ ! -s $MOCK_DOCKER_CALLS ]]
: > "$MOCK_DOCKER_CALLS"
if bash "$project/environnement/scripts/site.sh" --windows-dev worker "$fixture/missing.env"; then
    echo 'Configuration absente acceptée.' >&2; exit 1
fi
[[ ! -s $MOCK_DOCKER_CALLS ]]
: > "$MOCK_DOCKER_CALLS"
bash "$project/environnement/scripts/site.sh" --windows-dev scheduler "$fixture/production.env"
grep -Fq -- '--profile scheduler up -d --no-build --pull never scheduler' "$MOCK_DOCKER_CALLS"
if grep -Fq -- '--no-deps scheduler' "$MOCK_DOCKER_CALLS"; then
    echo 'Le profil explicite a été traité comme le profil local.' >&2; exit 1
fi
printf 'SITE_ENV=local\nDATABASE_MOUNT_TYPE=bind\nDATABASE_MOUNT_SOURCE=C:/missing\n' > "$project/.env"
: > "$MOCK_DOCKER_CALLS"
if bash "$project/environnement/scripts/site.sh" --windows-dev worker; then
    echo 'Montage sans politique de redémarrage sûre accepté.' >&2; exit 1
fi
[[ ! -s $MOCK_DOCKER_CALLS ]]
printf 'SITE_ENV=local\n' > "$project/.env"
for action in doctor start apply install; do
    : > "$MOCK_DOCKER_CALLS"
    : > "$MOCK_INIT_CALLS"
    : > "$MOCK_RELEASE_CALLS"
    bash "$project/environnement/scripts/site.sh" --windows-dev "$action"
    if [[ $action == doctor ]]; then grep -Fxq -- '--windows --check-only' "$MOCK_INIT_CALLS"
    else grep -Fxq -- '--windows --non-interactive' "$MOCK_INIT_CALLS"; fi
    if [[ $action == install ]]; then grep -Fq -- 'install ' "$MOCK_RELEASE_CALLS"; fi
done
for option in 'update --check' 'update' 'rollback --confirm-compatible'; do
    : > "$MOCK_RELEASE_CALLS"
    # Options are fixed synthetic words; intentional splitting.
    # shellcheck disable=SC2086
    bash "$project/environnement/scripts/site.sh" --windows-dev $option
    [[ -s $MOCK_RELEASE_CALLS ]] || { echo "Action de publication non appelée : $option" >&2; exit 1; }
done
: > "$MOCK_DOCKER_CALLS"
if MOCK_INIT_STATUS=1 bash "$project/environnement/scripts/site.sh" --windows-dev start; then
    echo 'Échec des prérequis ignoré.' >&2; exit 1
fi
[[ ! -s $MOCK_DOCKER_CALLS ]]
echo 'Services Windows synthétiques : OK.'
