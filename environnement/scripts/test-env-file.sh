#!/usr/bin/env bash
# Isolated launcher selection tests; all internal commands and Docker are mocked.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
tmp_root=$(cd -- "${TMPDIR:-/tmp}" && pwd -P)
fixture=$(mktemp -d "$tmp_root/jdg-env-test-XXXXXXXX")
fixture=$(cd -- "$fixture" && pwd -P)
case "$fixture" in "$tmp_root"/jdg-env-test-*) ;; *) echo 'Fixture invalide.' >&2; exit 1 ;; esac
trap 'rm -rf -- "$fixture"' EXIT
project="$fixture/projet avec espaces"
mkdir -p "$project/environnement/scripts" "$project/environnement/config" "$fixture/bin" "$fixture/source directory"
cp "$root/jdgenest.sh" "$project/jdgenest.sh"
cp "$root/environnement/scripts/secret-mode.sh" "$project/environnement/scripts/secret-mode.sh"
for file in docker-compose.yml environnement/dev.yml environnement/prod.yml environnement/secrets-env.yml; do
    : > "$project/$file"
done
cat > "$project/environnement/scripts/mock.sh" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\0' "$@" > "$MOCK_CAPTURE"
MOCK
for name in site.sh init.sh backup.sh restore-isolated.sh migrate-legacy.sh permissions.sh artisan.sh; do
    cp "$project/environnement/scripts/mock.sh" "$project/environnement/scripts/$name"
done
cat > "$project/environnement/scripts/artisan.sh" <<'ARTISAN'
#!/usr/bin/env bash
set -euo pipefail
if [[ ${1:-} != --env-file ]]; then
    root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
    set -- --env-file "$root/.env" "$@"
fi
[[ -f ${2:-} ]] || exit 1
printf '%s\0' "$@" > "$MOCK_CAPTURE"
ARTISAN
cat > "$fixture/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
set -euo pipefail
hash=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
if [[ ${1:-} == inspect ]]; then printf '%s\n' "$hash"; exit 0; fi
case " $* " in
    *' config --hash site '*) printf 'site %s\n' "$hash"; exit 0 ;;
    *' ps -q site '*) printf '%064d\n' 1; exit 0 ;;
esac
printf '%s\0' "$@" > "$MOCK_CAPTURE"
DOCKER
chmod +x "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH" MOCK_CAPTURE="$fixture/capture"
default="$project/.env"
selected="$fixture/selected configuration.env"
explicit="$fixture/explicit configuration.env"
for file in "$default" "$selected" "$explicit"; do printf 'SITE_ENV=local\nSECRET_MODE=env\n' > "$file"; done
export JDGENEST_ENV_FILE="$selected"

assert_has() {
    local wanted=$1 item
    for item in "${actual[@]}"; do [[ $item != "$wanted" ]] || return 0; done
    printf 'Argument attendu absent : %s\n' "$wanted" >&2; exit 1
}
assert_lacks() {
    local denied=$1 item
    for item in "${actual[@]}"; do [[ $item != "$denied" ]] || { echo 'Argument inattendu.' >&2; exit 1; }; done
}
run() {
    rm -f -- "$MOCK_CAPTURE"
    bash "$project/jdgenest.sh" "$@" >/dev/null
    [[ -f $MOCK_CAPTURE ]] || { echo 'Commande simulée non appelée.' >&2; exit 1; }
    mapfile -d '' -t actual < "$MOCK_CAPTURE"
}

run status; assert_has "$selected"
run status "$explicit"; assert_has "$explicit"; assert_lacks "$selected"
run node start; assert_has "$selected"
run node start "$explicit"; assert_has "$explicit"; assert_lacks "$selected"
run update --check; assert_has "$selected"
run update --check "$explicit"; assert_has "$explicit"; assert_lacks "$selected"
run init --check; assert_has "$selected"
run init --check "$explicit"; assert_has "$explicit"; assert_lacks "$selected"
run init --from-dir "$fixture/source directory"; assert_has "$fixture/source directory"; assert_has "$selected"
run init --import-laravel "$explicit"; assert_has "$explicit"; assert_lacks "$selected"
JDGENEST_ENV_FILE="$fixture/missing" run init --help; assert_has --help
run backup --db "$fixture/archive"; assert_has "$selected"; assert_has --db; assert_has "$fixture/archive"
run backup --env-file "$explicit" --db "$fixture/archive"; assert_has "$explicit"; assert_lacks "$selected"
run restore --all "$fixture/archive"; assert_has "$selected"; assert_has --all
run permissions fix; assert_has "$selected"
run permissions fix --env-file "$explicit"; assert_has "$explicit"; assert_lacks "$selected"
run migrate-legacy "$fixture/input.sql" "$fixture/images" "$fixture/storage" "$fixture/archive"; assert_has "$selected"; assert_has "$fixture/input.sql"
run artisan 'route:list' '--path=deux mots'; assert_has "$selected"; assert_has '--path=deux mots'
run artisan --env-file "$explicit" 'route:list'; assert_has "$explicit"; assert_lacks "$selected"
JDGENEST_ENV_FILE= run artisan list; assert_has "$default"
JDGENEST_ENV_FILE="$fixture/missing" run artisan --env-file "$explicit" list; assert_has "$explicit"
if JDGENEST_ENV_FILE="$fixture/missing" bash "$project/jdgenest.sh" artisan list >/dev/null 2>&1; then
    echo 'Configuration sélectionnée absente acceptée.' >&2; exit 1
fi
echo 'JDGENEST_ENV_FILE : tests Bash synthétiques réussis.'
