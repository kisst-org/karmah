
options::declare-vars() {
    declare -gA option_func=()
    declare -gA option_fallback=()
    declare -gA option_value=()
    declare -gA option_name_func=()
}

options::init-module() {
    append-argparse-func parse-if-option
}

add-option-fallback() {
    local opt=$1; shift
    local fb; for fb in ${*//,/ }; do
        option_fallback[$opt]+=" $fb"
        option_func[$fb]=${option_func[$opt]}
    done
}

options-show-help() { list-help-items option; }

get-option-value() {
    local name=$1 default=${2:-}
    local opt_name=${name//_/-}
    local prefix=""
    local opt; for opt in $opt_name ${option_fallback[$opt_name]:-}; do
        local val="${option_value[$opt]:-}"
        # log-trace option "checking option $opt"
        if [[ ! -z $val ]]; then
            echo "$val"
            log-trace option "found option $opt $prefix with value \"$val\""
            return
        fi
        prefix="as fallback for $opt_name"
    done
    echo $default
}

set-option-value() {
    local name=$1 value="$2"
    log-verbose option "setting option $name to \"$value\""
    local name_func=${option_name_func[$name]:-}
    if [[ ! -z $name_func ]]; then
        name=$($name_func $name)
    fi
    option_value[$name]="$value"
}

parse-flag-option() {
    case $1 in
        --$option_name)       set-option-value $option_name true  ;;
        --$option_name=true)  set-option-value $option_name true  ;;
        --$option_name=false) set-option-value $option_name false ;;
        *) log-error option "unsupported syntax for flag option $1"
    esac
}
parse-value-option() {
    local value=${1#*=}
    if [[ $value == $1 ]]; then # --option=...
        value="$2"
        argparse_parse_count=2
    fi
    set-option-value $option_name "$value"
}

parse-if-option() {
    local arg=${1#--}
    if [[ $arg == $1 ]]; then return 0; fi  # not an argument starting with --...
    if [[ -z  $arg ]]; then return 0; fi  # ignore -- option

    local option_name=${arg/=*/}
    option_name=${option_name/:*/}
    local option_postfix=${arg/*:/}
    local func=${option_func[$option_name]:-}
    if [[ -z $func ]]; then return 0; fi   # not a known option
    argparse_parse_count=1 # options that need more argyments can set this
    $func "$@"
}


_add-option() {
    local short=$1 name=$2 arg=$3 summary="$4" func=$5
    if [[ ! -z $short ]]; then
        short=-$short
        argparse-add-short $short --$name;
    fi
    option_func[$name]=$func
    add-help-item "$short" --$name option:--$name "$arg" "$summary"
}
add-func-option()  { _add-option "$1" $2 "$3" "$4" option::$2; }
add-flag-option()  { _add-option "$1" $2  ""  "$3" parse-flag-option; }
add-value-option() { _add-option "$1" $2 "$3" "$4" parse-value-option; }

show-help-about-option() {
    local key=$1 type=$(help-item-type $1)  name=$(help-item-name $1)
    echo $type $name: ${help_item_summary[$key]:-no summary}
    echo
    show-text-for-help-item $key
}
