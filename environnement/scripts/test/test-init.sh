#!/usr/bin/env bash
# Synthetic menu tests. No Docker daemon or real project configuration.
set -euo pipefail
umask 077
scripts=$(cd "$(dirname "$0")/.." && pwd)
root=$(cd "$scripts/../.." && pwd)
source "$scripts/secrets-menu.sh"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
settings="$work/test.env"
secret_dir="$work/private"
key_dir=$secret_dir
files=(db_password db_root redis_password app_key)
windows=0
readonly_mode=0
project=synthetic
source_dir=
resolved='volumes:
  database:
    name: renamed_database
  storage:
    name: synthetic_storage
  images:
    name: synthetic_images'
docker() {
    [[ $1 == volume && $2 == ls ]] || return 1
    if (( $# == 3 )); then printf '%s\n' "$existing"; fi
}
existing=renamed_database
if check_volumes; then exit 1; fi
existing=
check_volumes
mode=auto
printf '%s\n' 'OTHER=untouched' 'SECRET_DB_PASSWORD=sample' 'SECRET_DB_ROOT=rootpass' \
    'SECRET_REDIS_PASSWORD=abcdef' "SECRET_APP_KEY=base64:$(openssl rand -base64 32)" > "$settings"
run_init > "$work/log" <<< $'5\n2\no\no'
grep -qx OTHER=untouched "$settings"
[[ $(grep -c "=''" "$settings") == 4 && $(cat "$secret_dir/db_password") == sample ]]
if grep -qE 'sample|rootpass|abcdef' "$work/log"; then exit 1; fi
mode=check
readonly_mode=1
run_init > /dev/null
readonly_mode=0
mode=manual
secret_dir="$work/manual"
files=(db_root)
run_init > "$work/log" <<< $'test-only\ntest-only'
[[ $(cat "$secret_dir/db_root") == test-only ]]
if grep -q test-only "$work/log"; then exit 1; fi
mode=from-dir
source_dir=$secret_dir
secret_dir="$work/copy"
run_init > /dev/null
cmp "$source_dir/db_root" "$secret_dir/db_root"
mode=fresh
secret_dir="$work/fresh"
files=(app_key db_password db_root redis_password)
run_init > /dev/null
[[ $(wc -c < "$secret_dir/app_key") -eq 51 && $(wc -c < "$secret_dir/db_root") -eq 64 ]]
echo OK
