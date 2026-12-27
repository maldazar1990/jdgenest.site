# Normalise l'interface Task avant l'entrée des scripts de sauvegarde/restauration.
# Le script appelant fournit root et reçoit archive_args.
archive_task_args() {
    local windows=false settings scope=--all
    if [[ ${1:-} == --windows-dev ]]; then windows=true; shift; fi
    settings="$root/.env"
    if [[ ${1:-} == --env-file ]]; then
        [[ $# -ge 2 ]] || { echo 'Fichier de configuration requis.' >&2; return 64; }
        settings=$2
        windows=false
        shift 2
    elif [[ -n ${JDGENEST_ENV_FILE:-} ]]; then
        settings=$JDGENEST_ENV_FILE
        windows=false
    fi
    case ${1:-} in --db|--files|--all) scope=$1; shift ;; esac
    [[ $# -eq 1 && $1 != --* && -f $settings ]] || {
        echo 'Usage : task backup|restore -- [--env-file FICHIER] [--db|--files|--all] DOSSIER' >&2
        return 64
    }
    archive_args=()
    if $windows; then archive_args+=(--windows-dev); fi
    archive_args+=("$scope" "$settings" "$1")
}
