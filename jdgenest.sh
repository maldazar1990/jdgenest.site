#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ ${1:-} == init ]]; then
    [[ $# == 1 ]] || { echo 'Usage : jdgenest init' >&2; exit 64; }
    exec bash "$root/environnement/init.sh"
fi
if [[ $# -eq 1 && $1 != help && $1 != --help && $1 != -h && -f "$root/.env" ]]; then
    exec bash "$root/environnement/site.sh" "$1" "$root/.env"
fi
exec bash "$root/environnement/site.sh" "$@"
