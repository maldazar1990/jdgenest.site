#!/usr/bin/env bash
# Exercise release orchestration without a Docker socket, network or application data.
set -euo pipefail
source "$(dirname "$0")/../release.sh"
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
root="$fixture/project"
mkdir -p "$root/environnement/scripts" "$fixture/backups" "$fixture/git"
settings="$root/server.defaults"
touch "$settings" "$root/environnement/scripts/init.sh"
run_init() { bash "$root/environnement/scripts/init.sh" "$1" "$settings"; }
printf '%s\n' 'echo backup >> "$LOG"' 'exit "${BACKUP_STATUS:-0}"' > "$root/environnement/scripts/backup.sh"
export LOG="$fixture/events"
compose=(docker compose)
async=(-f async.yml)
old_site="sha256:$(printf '1%.0s' {1..64})"
old_web="sha256:$(printf '2%.0s' {1..64})"
candidate_site="sha256:$(printf '3%.0s' {1..64})"
candidate_web="sha256:$(printf '4%.0s' {1..64})"
sha=$(printf 'a%.0s' {1..40})
migration_hash="sha256:$(printf '5%.0s' {1..64})"
next_migration_hash="sha256:$(printf '6%.0s' {1..64})"
registry_setting=ghcr.io/example/test
backup_setting="$fixture/backups"
mock_platform=linux/arm64
mock_environment=production
action=update
option=
git() {
    echo "git $*" >> "$LOG"
    case $1 in
        rev-parse) if [[ $2 == --absolute-git-dir ]]; then echo "$fixture/git"; else echo "$sha"; fi ;;
        symbolic-ref|fetch|status|merge-base|merge|diff|sparse-checkout) ;;
        config) return 1 ;;
        *) return 99 ;;
    esac
}
docker() {
    echo "docker $*" >> "$LOG"
    case "$*" in
        'ps -a --format '*) echo "${OWNER:-}" ;;
        'compose config --environment') printf 'SITE_ENV=%s\nRELEASE=test\nJDGENEST_GHCR=%s\nJDGENEST_BACKUP_DIR=%s\nJDGENEST_STATE_DIR=%s\nCOMPOSE_PROJECT_NAME=synthetic\n' "$mock_environment" "$registry_setting" "$backup_setting" "${JDGENEST_STATE_DIR:-}" ;;
        'compose config') echo 'name: synthetic' ;;
        *'ps --status running --services') echo worker ;;
        'compose ps -q '*) echo "$4" ;;
        'inspect --format '{{*site) echo "$old_site" ;;
        'inspect --format '{{*web) echo "$old_web" ;;
        'info --format '*) echo "$mock_platform" ;;
        'image inspect '*Architecture*) echo "${IMAGE_PLATFORM:-$mock_platform} ${LABEL:-$sha}" ;;
        'image inspect '*'-site:'*) echo "$candidate_site" ;;
        'image inspect '*'-web:'*) echo "$candidate_web" ;;
        'image inspect '*'-site@'*) echo "$candidate_site" ;;
        'image inspect '*'-web@'*) echo "$candidate_web" ;;
        'image inspect '*'-node:'*) echo "$candidate_site" ;;
        'image inspect '*'-composer:'*) echo "$candidate_web" ;;
        'pull '*web*) [[ ${FAIL_WEB_PULL:-0} != 1 ]] ;;
        'pull '*node*) [[ ${FAIL_NODE_PULL:-0} != 1 ]] ;;
        'image inspect '*|pull*|'image tag '*|*'config --quiet'|*' up -d '*) ;;
        *'exec -T site '*)
            if [[ -f $fixture/fail ]]; then rm "$fixture/fail"; return 1; fi ;;
        *'exec -T web '*) ;;
        *) echo "Commande inattendue : $*" >&2; return 99 ;;
    esac
}
run() {
    local result=0
    : > "$LOG"
    set +e
    (set -e; release_main) > "$fixture/output" 2>&1
    result=$?
    set -e
    if [[ $result != "$1" ]]; then cat "$fixture/output" >&2; exit 1; fi
}
option=--check
run 0
if grep -Eq '^docker|^git merge ' "$LOG"; then exit 1; fi
option=
OWNER='jdgenest-site:test another' run 1
backup_setting=
run 1
backup_setting="$fixture/backups"
LABEL=wrong run 1
if grep -q 'image tag' "$LOG"; then exit 1; fi
export BACKUP_STATUS=1
run 1
unset BACKUP_STATUS
if grep -q 'image tag' "$LOG"; then exit 1; fi
run 0
grep -qx backup "$LOG"
grep -q 'profile worker up' "$LOG"
if grep -q 'profile scheduler up' "$LOG"; then exit 1; fi
grep -q 'git merge --ff-only' "$LOG"
grep -q "image tag $candidate_site jdgenest-site:test" "$LOG"
action=rollback
option=--confirm-compatible
old_site_saved=$old_site
old_site=$candidate_site old_web=$candidate_web run 0
grep -q "image tag $old_site_saved jdgenest-site:test" "$LOG"
action=update
option=
touch "$fixture/fail"
run 1
grep -q "image tag $old_site jdgenest-site:test" "$LOG"
if grep -q 'git merge --ff-only' "$LOG"; then exit 1; fi
registry_setting=
run 1
if grep -q 'image tag' "$LOG"; then exit 1; fi
registry_setting=ghcr.io/example/test
mock_platform=linux/amd64
run 0
grep -q 'pull --platform linux/amd64' "$LOG"
mock_platform=linux/arm/v7
run 1
if grep -q 'pull\|image tag' "$LOG"; then exit 1; fi
mock_platform=linux/arm64
IMAGE_PLATFORM=linux/amd64 run 1
if grep -q 'image tag' "$LOG"; then exit 1; fi
FAIL_WEB_PULL=1 run 1
if grep -q 'image tag' "$LOG"; then exit 1; fi
mock_environment=local
run 0
grep -q -- "-site:dev-$sha" "$LOG"
grep -q -- "-node:dev-$sha" "$LOG"
grep -q -- "-composer:dev-$sha" "$LOG"
grep -q 'jdgenest-node:dev' "$LOG"
if grep -q 'buildx\| compose build\|--build ' "$LOG"; then exit 1; fi
FAIL_NODE_PULL=1 run 1
if grep -q 'image tag' "$LOG"; then exit 1; fi
action=install
run 0
grep -q -- "-web:dev-$sha" "$LOG"
grep -q "image tag $candidate_site jdgenest-site:test" "$LOG"
FAIL_WEB_PULL=1 run 1
if grep -q 'image tag' "$LOG"; then exit 1; fi
registry_setting=
run 1
if grep -q 'pull\|image tag' "$LOG"; then exit 1; fi

# Kit mode never invokes Git, pulls pinned manifests, and rejects config drift.
mock_environment=production
registry_setting=ghcr.io/example/test
JDGENEST_STATE_DIR="$fixture/kit-state"
mkdir "$JDGENEST_STATE_DIR"
printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=%s\n' "$sha" "$candidate_site" "$candidate_web" "$migration_hash" > "$root/release.manifest"
printf 'services: {}\n' > "$root/docker-compose.yml"
action=install
run 0
grep -q -- "-site@$candidate_site" "$LOG"
if grep -q '^git ' "$LOG"; then exit 1; fi
# Simulate macOS, where shasum is present and sha256sum is typically absent.
(
    command() {
        if [[ $1 == -v && $2 == sha256sum ]]; then return 1; fi
        if [[ $1 == -v && $2 == shasum ]]; then return 0; fi
        builtin command "$@"
    }
    shasum() {
        [[ $1 == -a && $2 == 256 ]] || return 1
        shift 2
        sha256sum "$@"
    }
    work=$fixture
    kit_configuration
    cmp "$fixture/config" "$JDGENEST_STATE_DIR/jdgenest-synthetic.config"
)
run 1
if grep -q 'docker pull\|image tag\|^backup$' "$LOG"; then exit 1; fi
action=update option=--check
run 0
if grep -q '^git \|^docker pull\|image tag' "$LOG"; then exit 1; fi
printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=%s\n' "$sha" "$candidate_site" "$candidate_web" "$next_migration_hash" > "$root/release.manifest"
run 0
grep -q 'migrations ont changé' "$fixture/output"
if grep -q '^docker pull\|image tag' "$LOG"; then exit 1; fi
printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=%s\n' "$sha" "$candidate_site" "$candidate_web" "$migration_hash" > "$root/release.manifest"
option=
run 0
grep -qx backup "$LOG"
if grep -q '^git ' "$LOG"; then exit 1; fi
printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=%s\n' "$sha" "$candidate_site" "$candidate_web" "$next_migration_hash" > "$root/release.manifest"
run 0
grep -q 'migrations ont changé' "$fixture/output"
grep -qx "$next_migration_hash" "$JDGENEST_STATE_DIR/jdgenest-synthetic.migrations"
action=rollback option=--confirm-compatible
old_site=$candidate_site old_web=$candidate_web run 0
grep -qx "$migration_hash" "$JDGENEST_STATE_DIR/jdgenest-synthetic.migrations"
printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=%s\n' "$sha" "$candidate_site" "$candidate_web" "$migration_hash" > "$root/release.manifest"
action=update option=
FAIL_WEB_PULL=1 run 1
if grep -q 'image tag\|^backup$' "$LOG"; then exit 1; fi
touch "$fixture/fail"
run 1
grep -q "image tag $old_site jdgenest-site:test" "$LOG"
if grep -q '^git ' "$LOG"; then exit 1; fi
action=rollback option=--confirm-compatible
old_site_saved=$old_site
old_site=$candidate_site old_web=$candidate_web run 0
grep -q "image tag $old_site_saved jdgenest-site:test" "$LOG"
action=update option=
printf '# changed\n' >> "$root/docker-compose.yml"
run 1
if grep -q 'docker pull\|image tag\|^backup$' "$LOG"; then exit 1; fi
action=install
run 1
if grep -q 'docker pull\|image tag\|^backup$' "$LOG"; then exit 1; fi
action=update
printf 'services: {}\n' > "$root/docker-compose.yml"
printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=%s\nREVISION=%s\n' "$sha" "$candidate_site" "$candidate_web" "$migration_hash" "$sha" > "$root/release.manifest"
run 1
if grep -q '^docker\|^git ' "$LOG"; then exit 1; fi
if command -v cygpath >/dev/null; then
    # A production config on Windows can use native drive paths. Docker is
    # still mocked; the filesystem paths point only at this test fixture.
    printf 'REVISION=%s\nSITE_DIGEST=%s\nWEB_DIGEST=%s\nMIGRATIONS_DIGEST=%s\n' "$sha" "$candidate_site" "$candidate_web" "$migration_hash" > "$root/release.manifest"
    JDGENEST_STATE_DIR=$(cygpath -w "$fixture/kit-state")
    backup_setting=$(cygpath -w "$fixture/backups")
    task_windows=1
    action=update option=
    run 0
    grep -qx backup "$LOG"
fi
echo OK
