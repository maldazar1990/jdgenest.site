# Source after settings is resolved.
secret_mode=$(sed -nE 's/^[[:space:]]*SECRET_MODE[[:space:]]*=[[:space:]]*([^#]*).*/\1/p' "$settings" | tr -d "\"'\r" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
if grep -Eq '^[[:space:]]*SECRET_MODE[[:space:]]*=' "$settings"; then
    [[ -n $secret_mode ]] || { echo 'SECRET_MODE vide.' >&2; exit 64; }
else
    secret_mode=file
fi
case "$secret_mode" in env|file) ;; *) echo 'SECRET_MODE invalide.' >&2; exit 64 ;; esac
