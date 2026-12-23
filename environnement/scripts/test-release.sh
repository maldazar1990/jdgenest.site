#!/usr/bin/env bash
# Exercise release orchestration without a Docker socket, network or application data.
set -euo pipefail
source "$(dirname "$0")/release.sh"
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
root="$fixture/project"
mkdir -p "$root/environnement/scripts" "$fixture/backups" "$fixture/git"
settings="$root/server.defaults"
touch "$settings" "$root/environnement/scripts/init.sh"
printf '%s\n' 'echo backup >> "$LOG"' 'exit "${BACKUP_STATUS:-0}"' > "$root/environnement/scripts/backup.sh"
export LOG="$fixture/events"
compose=(docker compose)
async=(-f async.yml)
old_site="sha256:$(printf '1%.0s' {1..64})"
old_web="sha256:$(printf '2%.0s' {1..64})"
candidate_site="sha256:$(printf '3%.0s' {1..64})"
candidate_web="sha256:$(printf '4%.0s' {1..64})"
sha=$(printf 'a%.0s' {1..40})
registry_setting=ghcr.io/example/test
backup_setting="$fixture/backups"
action=update
option=
git() {
    echo "git $*" >> "$LOG"
    case $1 in
        rev-parse) if [[ $2 == --absolute-git-dir ]]; then echo "$fixture/git"; else echo "$sha"; fi ;;
        symbolic-ref|fetch|status|merge-base|merge|diff) ;;
        *) return 99 ;;
    esac
}
docker() {
    echo "docker $*" >> "$LOG"
    case "$*" in
        'ps -a --format '*) echo "${OWNER:-}" ;;
        'compose config --environment') printf 'RELEASE=test\nJDGENEST_GHCR=%s\nJDGENEST_BACKUP_DIR=%s\n' "$registry_setting" "$backup_setting" ;;
        'compose config') echo 'name: synthetic' ;;
        *'ps --status running --services') echo worker ;;
        'compose ps -q '*) echo "$4" ;;
        'inspect --format '{{*site) echo "$old_site" ;;
        'inspect --format '{{*web) echo "$old_web" ;;
        'image inspect '*Architecture*) echo "linux/arm64 ${LABEL:-$sha}" ;;
        'image inspect '*'-site:'*) echo "$candidate_site" ;;
        'image inspect '*'-web:'*) echo "$candidate_web" ;;
        'image inspect '*|pull*|'image tag '*|*'config --quiet'|*' up -d '*) ;;
        *'exec -T site '*)
            if [[ -f $fixture/fail ]]; then rm "$fixture/fail"; return 1; fi ;;
        *'exec -T web '*) ;;
        'buildx build '*)
            while [[ $1 != --iidfile ]]; do shift; done
            case $2 in */site) echo "$candidate_site" > "$2" ;; */web) echo "$candidate_web" > "$2" ;; esac ;;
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
for option in '' --assets --composer --full; do
    run 0
    case $option in
        --assets) grep -q -- '--no-cache-filter assets' "$LOG" ;;
        --composer) grep -q -- '--no-cache-filter deps' "$LOG" ;;
        --full) grep -q -- '--pull --no-cache' "$LOG" ;;
        '') if grep -q -- '--no-cache' "$LOG"; then exit 1; fi ;;
    esac
done
echo OK
