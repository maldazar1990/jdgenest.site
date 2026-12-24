# Sourced by init.sh after Compose has resolved the selected project.
confirm() {
    local answer
    IFS= read -r -p "$1 [o/N] " answer || return 1
    [[ $answer == o || $answer == O || $answer == oui ]]
}

inspect_secrets() {
    local name path
    missing=()
    invalid=0
    local profile=serveur
    if (( windows )); then profile='développement Windows'; fi
    printf '\nProjet %s | %s | %s | Docker et Compose disponibles\nDossier : %s\n' "$project" "$profile" "$OSTYPE" "$secret_dir"
    if (( windows )); then printf 'Clé Windows : %s/app_key.dpapi\n' "$key_dir"; fi
    for name in "${files[@]}"; do
        path="$secret_dir/$name"
        if [[ $name == app_key.dpapi ]]; then path="$key_dir/$name"; fi
        if [[ ! -e $path && ! -L $path ]]; then
            missing+=("$name")
            printf '[--] %s absent\n' "$name"
        elif [[ -L $path || ! -s $path || ! -f $path || ! -r $path ]]; then
            printf '[!!] %s invalide ou illisible\n' "$name"; invalid=1
        else
            printf '[OK] %s\n' "$name"
        fi
    done
    if [[ ${JDGENEST_MAIL_SECRET:-0} != 1 ]]; then echo '[NA] mail_password facultatif'; fi
    if [[ -d $secret_dir && ! -w $secret_dir ]]; then echo 'Dossier en lecture seule.'; fi
    if [[ -d $secret_dir && $OSTYPE != msys* && $OSTYPE != cygwin* ]]; then
        local rights
        rights=$(stat -c %a "$secret_dir" 2>/dev/null || stat -f %Lp "$secret_dir")
        [[ $rights == 700 && -O $secret_dir ]] || echo 'Attention : vérifier le propriétaire et les droits (0700).'
    fi
}

check_volumes() {
    local attached all targets volume count=0
    [[ $project =~ ^[a-z0-9][a-z0-9_-]*$ ]] || return 1
    attached=$(docker volume ls -q --filter "label=com.docker.compose.project=$project") || return 1
    [[ -z $attached ]] || return 1
    all=$(docker volume ls -q) || return 1
    targets=$(awk '/^[^ ]/{v=($0=="volumes:")} v && /^    name: /{print $2}' <<< "$resolved")
    while IFS= read -r volume; do
        [[ $volume =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]] || return 1
        if grep -Fxq -- "$volume" <<< "$all"; then return 1; fi
        (( ++count ))
    done <<< "$targets"
    [[ $count == 3 ]]
}

clean_imports() (
    local name key tmp
    [[ -f $settings && ! -L $settings && -w $settings ]] || exit 1
    tmp=$(mktemp "$settings.clean.XXXXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    local keys=
    for name in "${imported[@]}"; do
        [[ -s $secret_dir/$name && -r $secret_dir/$name ]] || exit 1
        key="SECRET_$(printf '%s' "$name" | tr '[:lower:]' '[:upper:]')"
        keys="$keys $key"
    done
    awk -v keys="$keys " -F= '$1 ~ /^SECRET_[A-Z_]+$/ && index(keys," " $1 " ") && NF>1 {
        print $1 "=" sprintf("%c%c",39,39) ($0 ~ /\r$/ ? "\r" : ""); next
    } {print}' "$settings" > "$tmp"
    [[ $(cksum < "$settings") == "$before_import" ]] || { echo 'Configuration modifiée entre-temps. Nettoyage annulé.' >&2; exit 1; }
    mv -- "$tmp" "$settings"
)

run_init() {
    local choice method name key before_import
    local missing=() imported=() batch=()
    local invalid=0
    while :; do
        inspect_secrets
        (( ! invalid )) || { echo 'Corriger les fichiers invalides sans les écraser.' >&2; return 1; }
        if [[ $mode == fresh && ( -e $secret_dir || -L $secret_dir ) ]]; then
            echo 'Le dossier doit être nouveau pour --fresh.' >&2; return 1
        fi
        if (( ! ${#missing[@]} )) && [[ $mode != secrets ]]; then break; fi
        if (( readonly_mode )); then echo 'Rétablir les secrets originaux avant de continuer.' >&2; return 1; fi
        case $mode in
            auto|secrets)
                if (( ! ${#missing[@]} )); then echo 'Tous les fichiers sont présents.'
                elif check_volumes; then echo 'Aucun volume cible détecté. Génération possible pour un projet neuf.'
                else echo 'Volumes existants ou état incertain. Récupérer les secrets originaux.'; fi
                printf '%s\n' '1. Générer les secrets manquants' '2. Importer depuis la configuration' \
                    '3. Importer depuis un dossier' '4. Saisir avec confirmation' \
                    '5. Afficher les instructions' '6. Vérifier à nouveau' '0. Quitter'
                IFS= read -r -p 'Choix : ' choice || return 1
                case $choice in
                    0)
                        if (( ${#missing[@]} )); then echo 'Initialisation annulée.' >&2; return 1; fi
                        return 0 ;;
                    1) method=generate ;;
                    2)
                        method=from-env
                        for name in "${missing[@]}"; do
                            if [[ $name == app_key.dpapi ]]; then echo 'Clé DPAPI absente. Choisir 1, 3 ou 4.'; continue 2; fi
                            key="SECRET_$(printf '%s' "$name" | tr '[:lower:]' '[:upper:]')"
                            if grep -Eq "^$key=.+" "$settings" && ! grep -Fxq "$key=''" "$settings"; then
                                echo "$key : à valider"
                            else
                                echo "$key : à renseigner"
                            fi
                        done ;;
                    3)
                        method=from-dir
                        IFS= read -r -p 'Dossier source : ' source_dir || return 1
                        [[ -d $source_dir ]] || { echo 'Dossier source introuvable.'; continue; }
                        for name in "${missing[@]}"; do
                            if [[ ! -s "$source_dir/${name%.dpapi}" ]]; then
                                echo "Source absente ou vide : ${name%.dpapi}"; continue 2
                            fi
                        done ;;
                    4) method=manual ;;
                    5) cat "$root/environnement/docs/init.txt"; continue ;;
                    6) mode=auto; continue ;;
                    *) continue ;;
                esac
                if (( ! ${#missing[@]} )); then echo 'Aucun secret manquant.'; continue; fi
                printf 'Fichiers à créer : %s\n' "${missing[*]}"
                confirm 'Continuer ?' || continue ;;
            fresh) method=generate ;;
            non-interactive) method=from-env ;;
            *) method=$mode ;;
        esac
        if [[ $method == generate ]]; then
            if ! check_volumes; then
                echo 'Génération refusée : volumes existants ou non vérifiables.' >&2
                [[ $mode == fresh ]] && return 1
                continue
            fi
            command -v openssl >/dev/null || { echo 'OpenSSL requis.' >&2; return 1; }
        elif [[ $method == from-dir && ! -d $source_dir ]]; then
            echo 'Dossier source introuvable.' >&2; return 1
        fi
        if [[ $method == from-env && ( $mode == auto || $mode == secrets ) ]]; then
            before_import=$(cksum < "$settings")
        fi
        imported=("${missing[@]}")
        batch=()
        local separate_key=0
        for name in "${missing[@]}"; do
            if [[ $name == app_key.dpapi && $method == from-env ]]; then
                echo 'La clé DPAPI nécessite la génération, la saisie ou un fichier app_key.' >&2; return 1
            elif [[ $name == app_key.dpapi && $key_dir != "$secret_dir" ]]; then
                separate_key=1
            else
                batch+=("$name")
            fi
        done
        if (( windows )); then mkdir -p -- "$(dirname "$key_dir")"; fi
        if (( ${#batch[@]} )); then
            if ! bash "$scripts/prepare-secrets.sh" "$settings" "$secret_dir" --method "$method" "$source_dir" "${batch[@]}"; then
                [[ $mode == auto || $mode == secrets ]] && continue
                return 1
            fi
        fi
        if (( separate_key )); then
            bash "$scripts/prepare-secrets.sh" "$settings" "$key_dir" --method "$method" "$source_dir" app_key.dpapi
        fi
        inspect_secrets
        (( ! invalid && ! ${#missing[@]} )) || return 1
        if [[ $method == from-env && ( $mode == auto || $mode == secrets ) ]]; then
            if confirm 'Vider uniquement les champs importés dans la configuration ?'; then clean_imports; fi
        fi
        break
    done
    echo 'Fichiers vérifiés. Sauvegarder les secrets. Suite : jdgenest install, start, status ou doctor.'
}
