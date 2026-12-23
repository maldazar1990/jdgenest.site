#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
case "${SHELL##*/}" in
    bash) profile="$HOME/.bashrc" ;;
    zsh) profile="$HOME/.zshrc" ;;
    *) echo 'Shell non pris en charge : utiliser bash ou zsh.' >&2; exit 1 ;;
esac
if [[ -f "$profile" ]] && grep -Fq '# jdgenest command' "$profile"; then
    echo 'Une configuration jdgenest existe déjà dans le profil ; vérifier manuellement.' >&2
    exit 1
fi
printf -v target '%q' "$root/jdgenest.sh"
printf '\n# jdgenest command\njdgenest() { bash %s "$@"; }\n' "$target" >> "$profile"
printf 'Commande installée dans %s. Ouvrez un nouveau terminal.\n' "$profile"
