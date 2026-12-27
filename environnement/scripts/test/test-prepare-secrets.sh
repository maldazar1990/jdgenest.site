#!/usr/bin/env bash
set -euo pipefail
helper="$(dirname "$0")/../prepare-secrets.sh"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
settings="$work/test.env"
dir="$work/private"
prepare() { bash "$helper" "$settings" "$dir" "$@"; }
printf "%s\r\n" "SECRET_DB_PASSWORD='fake # \$test'" "SECRET_REDIS_PASSWORD='invalid'" > "$settings"
if prepare db_password redis_password > "$work/log" 2>&1; then exit 1; fi
[[ ! -e $dir ]]
if grep -qE 'fake|invalid[^e]' "$work/log"; then exit 1; fi
prepare db_password
[[ $(cat "$dir/db_password") == 'fake # $test' ]]
printf '%s\n' SECRET_DB_PASSWORD=changed SECRET_REDIS_PASSWORD=abcdef > "$settings"
prepare db_password redis_password
[[ $(cat "$dir/db_password") == 'fake # $test' && $(cat "$dir/redis_password") == abcdef ]]
if prepare mail_password 2>/dev/null; then exit 1; fi
printf '%s\n' SECRET_MAIL_PASSWORD=one SECRET_MAIL_PASSWORD=two >> "$settings"
if prepare mail_password 2>/dev/null; then exit 1; fi
touch "$dir/db_root"
echo SECRET_DB_ROOT=example >> "$settings"
if prepare db_root 2>/dev/null; then exit 1; fi
[[ ! -s $dir/db_root ]]
echo OK
