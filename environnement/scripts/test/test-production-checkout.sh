#!/usr/bin/env bash
set -euo pipefail
script_dir=$(cd -- "$(dirname "$0")/.." && pwd)
source "$script_dir/release.sh"
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture" "$fixture-upstream"; rm -f -- "$fixture.production" "$fixture.development"' EXIT
cd "$fixture"
git init -q
git config user.name Test
git config user.email test@example.invalid
mkdir -p docs wiki-brouillon .github/workflows code/tests code/resources/js environnement/docs environnement/scripts install
cp "$script_dir/site.sh" "$script_dir/release.sh" "$script_dir/compose-context.sh" environnement/scripts/
printf 'tracked\n' > docs/tracked.md
printf 'local\n' > docs/local.md
printf 'tracked wiki\n' > wiki-brouillon/Home.md
printf 'local wiki\n' > wiki-brouillon/local.md
printf 'example\n' > .env.example
printf 'readme\n' > LIRE-MOI.txt
printf 'workflow\n' > .github/workflows/test.yml
printf 'test\n' > code/tests/smoke.php
printf 'package\n' > code/package.json
printf 'local workflow\n' > .github/local.yml
printf 'instructions\n' > install/README.md
printf 'local\n' > install/local.txt
printf 'source\n' > code/resources/js/app.js
printf 'required\n' > environnement/docs/aide.txt
git add .env.example LIRE-MOI.txt .github/workflows/test.yml docs/tracked.md wiki-brouillon/Home.md code/tests/smoke.php code/package.json code/resources/js/app.js environnement/docs/aide.txt environnement/scripts/ install/README.md
git commit -qm initial
printf 'SITE_ENV=production\n' > "$fixture.production"
printf 'SITE_ENV=local\n' > "$fixture.development"
if bash environnement/scripts/site.sh clean "$fixture.development" >/dev/null 2>&1; then
    echo 'Nettoyage accepté en développement.' >&2; exit 1
fi
printf 'dirty\n' >> environnement/docs/aide.txt
if bash environnement/scripts/site.sh clean "$fixture.production" >/dev/null 2>&1; then
    echo 'Nettoyage accepté avec modifications suivies.' >&2; exit 1
fi
git restore environnement/docs/aide.txt
production_checkout_patterns previous | git sparse-checkout set --no-cone --stdin
[[ -f install/README.md ]]
bash environnement/scripts/site.sh clean "$fixture.production"
[[ ! -e install/README.md && -f install/local.txt ]]
git sparse-checkout disable
production_checkout_patterns legacy | git sparse-checkout set --no-cone --stdin
[[ -f wiki-brouillon/Home.md ]]
bash environnement/scripts/site.sh clean "$fixture.production"
[[ ! -e docs/tracked.md && ! -e wiki-brouillon/Home.md && ! -e .env.example && ! -e LIRE-MOI.txt && ! -e code/resources/js/app.js ]]
[[ ! -e .github/workflows/test.yml && ! -e code/tests/smoke.php && ! -e code/package.json && ! -e install/README.md ]]
[[ -f docs/local.md && -f wiki-brouillon/local.md && -f .github/local.yml && -f install/local.txt && -f environnement/docs/aide.txt ]]
[[ -z $(git status --porcelain --untracked-files=no) ]]
git clone -q "$fixture" "$fixture-upstream"
(
    cd "$fixture-upstream"
    git config user.name Test
    git config user.email test@example.invalid
    printf 'new\n' > code/resources/js/new.js
    git add code/resources/js/new.js
    git commit -qm update
)
git fetch -q "$fixture-upstream" HEAD
git merge -q --ff-only FETCH_HEAD
[[ ! -e code/resources/js/new.js && -f docs/local.md ]]
rm -rf -- "$fixture-upstream"
clean_production_checkout
git sparse-checkout disable
[[ -f docs/tracked.md && -f code/resources/js/app.js ]]
git sparse-checkout set --no-cone --stdin <<<'/environnement/'
if clean_production_checkout; then
    echo 'La configuration personnalisée a été remplacée.' >&2
    exit 1
fi
[[ $(git sparse-checkout list) == /environnement/ ]]
echo 'Checkout de production : OK.'
