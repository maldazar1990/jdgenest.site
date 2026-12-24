#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ $# == 3 && -f $1 && -f $2 ]] || { echo 'Usage : import-laravel-env.sh SOURCE MODELE DESTINATION' >&2; exit 64; }
source_file=$1 template=$2 destination=$3
[[ ! -e $destination && ! -L $destination ]] || { echo 'La configuration cible existe déjà ; aucun remplacement effectué.' >&2; exit 1; }
tmp=$(mktemp "${destination}.import.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
# Only presentation settings are portable to local development. Never evaluate dotenv as shell.
awk '
BEGIN { split("APP_NAME APP_DESCRIPTION LOCAL LOCAL_COMPLETE", a, " "); for (i in a) allowed[a[i]]=1 }
FNR==NR {
 line=$0; sub(/\r$/, "", line)
 if (line !~ /^[A-Za-z_][A-Za-z0-9_]*=/) next
 key=line; sub(/=.*/, "", key)
 if (!(key in allowed)) next
 if (seen[key]++) { print "Champ importable dupliqué : " key > "/dev/stderr"; failed=1; next }
 value=substr(line, length(key)+2)
 # Accept simple unquoted or quoted literals only; no expansion, escapes or comments.
 if (value ~ /[$\\`#]/ || value ~ /[\047]/ || value ~ /".*".*"/ || (value ~ /"/ && value !~ /^"[^"]*"$/) || (value !~ /^"/ && value ~ /[[:space:]]/)) {
  print "Valeur non prise en charge pour " key > "/dev/stderr"; failed=1; next
 }
 values[key]=value; next
}
{
 line=$0; key=line; sub(/=.*/, "", key)
 if (key in values && line ~ /^[A-Za-z_][A-Za-z0-9_]*=/) line=key "=" values[key]
 print line
}
END { if (failed) exit 1 }
' "$source_file" "$template" > "$tmp" || exit 1
# noclobber protects a file created after the initial check.
(set -C; cat "$tmp" > "$destination") || { echo 'Création impossible ; vérifier la cible.' >&2; exit 1; }
echo 'Configuration créée. Vérifier les paramètres locaux avant init ; les secrets ne sont pas importés.'
