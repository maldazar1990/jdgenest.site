#!/usr/bin/env bash
set -euo pipefail
umask 077

# Read only literal assignments. Never source a configuration file.
read_setting() {
    local line found=0
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line == "$key="* ]] || continue
        (( ++found ))
        value=${line#*=}
        if [[ $value == \'*\' && ${#value} -ge 2 ]]; then
            value=${value:1:${#value}-2}
            [[ $value != *"'"* && $value != *\\* ]] || value=
        elif [[ ! $value =~ ^[a-zA-Z0-9_./:+=@%-]+$ ]]; then
            value=
        fi
    done < "$settings"
    [[ $found == 1 ]] || value=
}

prepare_secrets() (
    local i settings=$1 dir=$2 name key value mode confirm path method=from-env source_dir=
    shift 2
    if [[ $1 == --method ]]; then method=$2; source_dir=$3; shift 3; fi
    local pending=() values=()
    for name in "$@"; do
        case "$name" in app_key.dpapi|app_key|db_password|db_root|redis_password|mail_password) ;; *) return 64 ;; esac
        if [[ -e "$dir/$name" || -L "$dir/$name" ]]; then
            [[ ! -L "$dir/$name" && -f "$dir/$name" && -s "$dir/$name" && -r "$dir/$name" ]] || {
                echo "Secret existant invalide : $name" >&2; return 1
            }
            continue
        fi
        key="SECRET_$(printf '%s' "${name%.dpapi}" | tr '[:lower:]' '[:upper:]')"
        value=
        case $method in
            generate)
                case $name in
                    app_key|app_key.dpapi) value=$(openssl rand -base64 32); value="base64:$value" ;;
                    mail_password) echo 'Fournir le mot de passe SMTP séparément.' >&2; return 1 ;;
                    *) value=$(openssl rand -hex 32) ;;
                esac ;;
            from-dir)
                path="$source_dir/${name%.dpapi}"
                [[ -f $path && ! -L $path && -r $path ]] || { echo "Source invalide : $name" >&2; return 1; }
                value=$(cat -- "$path")
                value=${value%$'\r'} ;;
            manual)
                IFS= read -rs -p "$name : " value; echo >&2
                IFS= read -rs -p "Confirmer $name : " confirm; echo >&2
                [[ $value == "$confirm" ]] || { echo 'Saisies différentes.' >&2; return 1; } ;;
            from-env)
                [[ $name != app_key.dpapi ]] || { echo 'Clé DPAPI absente. Utiliser init --secrets.' >&2; return 1; }
                read_setting ;;
            *) return 64 ;;
        esac
        if [[ $value == *$'\n'* || $value == *$'\r'* || ! $value =~ [^[:space:]] ]] ||
           [[ $name == redis_password && ! $value =~ ^[a-fA-F0-9]+$ ]] ||
           [[ ${name%.dpapi} == app_key && ! $value =~ ^base64:[A-Za-z0-9+/]{43}=$ ]]; then
            echo "Secret absent ou invalide : $name ($key)" >&2; return 1
        fi
        if [[ $name == app_key.dpapi ]]; then
            value=$(printf '%s\n' "$value" | powershell.exe -NoProfile -NonInteractive -File "$(cygpath -w "$(dirname "$0")/protect-key.ps1")")
            [[ -n $value ]] || return 1
        fi
        pending+=("$name")
        values+=("$value")
    done
    (( ${#pending[@]} )) || return 0
    [[ ! -L $dir ]] || return 1
    [[ -d $dir ]] || mkdir -m 700 -- "$dir"
    case "$OSTYPE" in
        msys*|cygwin*) ;;
        *)
            mode=$(stat -c %a "$dir" 2>/dev/null || stat -f %Lp "$dir")
            [[ $mode == 700 && -O $dir ]] || { echo 'SECRET_DIR doit être privé (0700).' >&2; return 1; } ;;
    esac
    for i in "${!pending[@]}"; do
        name=${pending[i]}
        tmp=$(mktemp "$dir/.secret.XXXXXXXX")
        trap 'rm -f -- "$tmp"' EXIT
        printf '%s' "${values[i]}" > "$tmp"
        # Container users need read access inside the private directory.
        case "$OSTYPE" in msys*|cygwin*) ;; *) chmod 0444 "$tmp" ;; esac
        ln -- "$tmp" "$dir/$name"
        rm -f -- "$tmp"
        trap - EXIT
    done
)
prepare_secrets "$@"
