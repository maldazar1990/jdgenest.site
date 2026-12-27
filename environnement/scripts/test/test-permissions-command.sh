#!/usr/bin/env bash
set -euo pipefail
scripts=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/bin"
printf 'SECRET_MODE=env\n' > "$fixture/settings"
export MOCK_LOG="$fixture/log"
cat > "$fixture/bin/docker" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
id=abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789
case "$1" in
  compose)
    case " $* " in
      *' config '*) echo 'name: test-project' ;;
      *' ps -a -q site '*) echo "$id" ;;
      *) exit 9 ;;
    esac ;;
  volume)
    case "${*: -1}" in
      test-storage) echo "local|${MOCK_OWNER:-test-project}|storage|null|synthetic" ;;
      test-images) echo 'local|test-project|images|null|synthetic' ;;
      *) exit 9 ;;
    esac ;;
  ps)
    case " $* " in *' -a '*) echo "$id" ;; esac ;;
  inspect)
    case "$3" in
      *com.docker.compose.project*) echo test-project ;;
      *com.docker.compose.service*) echo site ;;
      *'.Image'*) printf 'sha256:%064d\n' 0 ;;
      *'/srv/site/storage'*) echo 'volume test-storage' ;;
      *'/srv/site/public/images'*) echo 'volume test-images' ;;
      *) exit 9 ;;
    esac ;;
  run)
    printf '%s\n' "${*: -1}" >> "$MOCK_LOG"
    cat >/dev/null
    echo 'plan synthétique' ;;
  *) exit 9 ;;
esac
EOF
chmod +x "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH"
: > "$MOCK_LOG"
if printf 'NON\n' | bash "$scripts/permissions.sh" "$fixture/settings" >/dev/null 2>&1; then exit 1; fi
if grep -qx fix "$MOCK_LOG"; then echo 'Modification avant confirmation.' >&2; exit 1; fi
: > "$MOCK_LOG"
if printf 'OUI\n' | MOCK_OWNER=other bash "$scripts/permissions.sh" "$fixture/settings" >/dev/null 2>&1; then exit 1; fi
if [[ -s $MOCK_LOG ]]; then echo 'Volume étranger accepté.' >&2; exit 1; fi
: > "$MOCK_LOG"
printf 'OUI\n' | bash "$scripts/permissions.sh" "$fixture/settings" >/dev/null
[[ $(grep -xc fix "$MOCK_LOG") == 1 ]]
echo 'Confirmation et refus des volumes étrangers : OK (Docker simulé).'
