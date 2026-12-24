#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
target="$root/jdgenest.sh"

reset=false

case "${1:-}" in
    --reset|-Reset) reset=true ;;
    --help|-h)
        echo "Usage : $0 [--reset]"
        exit 0
        ;;
    "") ;;
    *)
        echo "Option inconnue : $1" >&2
        exit 64
        ;;
esac

case "${SHELL##*/}" in
    bash) profile="$HOME/.bashrc" ;;
    zsh) profile="$HOME/.zshrc" ;;
    *)
        echo 'Shell non pris en charge : utiliser bash ou zsh.' >&2
        exit 1
        ;;
esac

start_marker='# BEGIN jdgenest command'
end_marker='# END jdgenest command'
legacy_marker='# jdgenest command'

if [[ ! -f "$target" ]]; then
    echo "Script introuvable : $target" >&2
    exit 1
fi

touch "$profile"

if grep -Fxq "$start_marker" "$profile" ||
   grep -Fxq "$legacy_marker" "$profile"; then

    if [[ "$reset" == false ]]; then
        echo 'Configuration existante. Utilisez --reset pour la réinstaller.' >&2
        exit 1
    fi

    # Vérifier que les blocs sont complets
    if ! awk -v start="$start_marker" -v end="$end_marker" '
        $0 == start {
            if (inside) exit 1
            inside = 1
        }
        $0 == end {
            if (!inside) exit 1
            inside = 0
        }
        END {
            if (inside) exit 1
        }
    ' "$profile"; then
        echo 'Bloc jdgenest incomplet. Vérification manuelle nécessaire.' >&2
        exit 1
    fi

    # Sauvegarde du profil
    backup="$(mktemp "${profile}.$(date +%Y%m%d-%H%M%S).XXXXXX.bak")"
    cp -p -- "$profile" "$backup"

    # Supprimer les anciennes configurations
    sed -i \
        -e '/^# BEGIN jdgenest command$/,/^# END jdgenest command$/d' \
        -e '/^# jdgenest command$/{N;/\njdgenest() { bash .* "\$@"; }$/d;}' \
        "$profile"

    printf '\033[33mAncienne configuration supprimée.\033[0m\n'
    printf 'Sauvegarde : %s\n' "$backup"
fi

# Protéger le chemin du script
printf -v quoted '%q' "$target"

# Installer la commande
{
    printf '\n%s\n' "$start_marker"
    printf 'jdgenest() {\n'
    printf '    bash %s "$@"\n' "$quoted"
    printf '}\n'
    printf '%s\n' "$end_marker"
} >> "$profile"

printf '\033[32mCommande installée dans %s.\033[0m\n' "$profile"
printf 'Ouvrez un nouveau terminal ou exécutez :\n'
printf 'source %q\n' "$profile"