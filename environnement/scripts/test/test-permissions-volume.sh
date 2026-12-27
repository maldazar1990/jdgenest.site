#!/usr/bin/env bash
set -euo pipefail
script=$(cd -- "$(dirname -- "$0")/.." && pwd)/permissions-volume.sh
image=${PERMISSIONS_TEST_IMAGE:-jdgenest-site:dev}
if command -v cygpath >/dev/null 2>&1; then
    script=$(cygpath -w "$script")
    export MSYS_NO_PATHCONV=1
fi
docker run --rm --network none --read-only --security-opt no-new-privileges --cap-drop ALL --cap-add CHOWN --cap-add FOWNER --cap-add DAC_OVERRIDE --user 0:0 --entrypoint sh \
    --mount "type=bind,src=$script,dst=/tmp/permissions-volume.sh,readonly" \
    --tmpfs /target/storage --tmpfs /target/images "$image" -ec '
    mkdir -p /target/storage/app /target/storage/framework/cache/data \
      /target/storage/framework/sessions /target/storage/framework/views /target/storage/logs
    chmod 755 /target/storage /target/images
    touch /target/storage/app/existing
    chmod 600 /target/storage/app/existing
    before=$(stat -c "%u:%g %a" /target/storage/app/existing)
    sh /tmp/permissions-volume.sh preview >/dev/null
    sh /tmp/permissions-volume.sh fix >/dev/null
    first=$(stat -c "%u:%g %a %z" /target/storage /target/storage/app /target/images)
    sh /tmp/permissions-volume.sh preview | grep -q "aucun changement"
    sh /tmp/permissions-volume.sh fix >/dev/null
    [ "$first" = "$(stat -c "%u:%g %a %z" /target/storage /target/storage/app /target/images)" ]
    [ "$before" = "$(stat -c "%u:%g %a" /target/storage/app/existing)" ]
    [ "$(stat -c "%u:%g" /target/storage/app)" = 33:33 ]
    chmod 1755 /target/storage
    if sh /tmp/permissions-volume.sh fix >/dev/null 2>&1; then
      echo "Bits spéciaux incorrectement acceptés." >&2; exit 1
    fi
    chmod 0755 /target/storage
    chmod 0772 /target/images
    chown 0:0 /target/storage
    if sh /tmp/permissions-volume.sh fix >/dev/null 2>&1; then
      echo "Mode 777 incorrectement accepté." >&2; exit 1
    fi
    [ "$(stat -c "%u:%g" /target/storage)" = 0:0 ]
    chmod 0755 /target/images
    rmdir /target/storage/framework/views
    ln -s /target/images /target/storage/framework/views
    chown 0:0 /target/storage
    if sh /tmp/permissions-volume.sh fix >/dev/null 2>&1; then
      echo "Lien symbolique incorrectement accepté." >&2; exit 1
    fi
    [ "$(stat -c "%u:%g" /target/storage)" = 0:0 ]
    echo "Correction synthétique, idempotence et refus des liens : OK."
'
