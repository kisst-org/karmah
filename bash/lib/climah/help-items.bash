help-items::declare-vars() {
    declare -g help_items_to_show=""
    declare -gA help_item_map=()
    declare -gA help_item_short=()
    declare -gA help_item_summary=()
    #declare -gA help_item_module=()
    declare -gA help_item_level=()
    declare -gA help_item_type=()
    declare -gA help_item_params=()
    declare -gA help_item_list=()
}


add-help-item() {
    local short=$1 name=$2 item=$3 params=$4 summary=$5
    local type=${item//:*/}
    local key=${module}::$item
    help_item_map[$key]=$key
    if [[ ! -z $short ]]; then
        help_item_short[$key]="$short"
    fi
    if [[ ! -z $name ]]; then
        help_item_map[$name]+=" $key"
    fi
    #help_item_module[$key]=$module
    if [[ -z ${help_item_level[$key]:-} ]]; then
        help_item_list[$module::$type]+=" $key"
        help_item_list[all::$type]+=" $key"
    fi
    help_item_level[$key]=$help_level
    help_item_params[$key]=$params
    help_item_summary[$key]=$summary
}

parse-if-help-item() {
    local keys=${help_item_map[$1]:-}
    key=${keys# } # items are added to the list with a space
    if [[ ! -z  ${keys} ]]; then
        help_items_to_show+=" $keys";
        argparse_understood_arg=true
    fi
}
help-item-module() { echo ${1//::*/}; }
help-item-type()   { local item=${1/*::/}; echo ${item/:*/}; }
help-item-name()   { local item=${1/*::/}; echo ${item/*:/}; }


help-is-visible() {
    local key=$1
    local lvl=${help_item_level[$key]}
    #local mod=${help_item_module[$key]}
    #if [[ ${help_show_module:-$mod} != $mod ]]; then
    #    echo false
    if [[ ${help_show_level:-basic} == *${lvl}* || ${help_show_level:-basic} == all ]]; then
        echo true
    else
        echo false
    fi
}

has-help-items() {
    local topic=$1
    local item len=1 slen=0
    for key in ${help_item_list[$topic]:-}; do
        if $(help-is-visible $key); then
            echo true
            return
        fi
    done
    echo false
}

_param-name() {
    local key=$1
    local param=${help_item_params[$key]}
    if [[ ! -z $param ]]; then
        if [[ $param == ... ]]; then
            echo " ..."
        else
            echo " <$param>"
        fi
    fi
}

list-help-items() {
    local topic topics="$*"
    local keys="" key
    for topic in $topics; do
        for key in ${help_item_list[$topic]:-}; do
            if $(help-is-visible $key); then
                keys+=" $key"
            fi
        done
    done
    show-help-items $keys
}


show-help-items() {
    # declare -p help_item_params | sed  's/" /"\n/g'
    local key keys="$@"
    local item len=1 slen=0
    for key in ${keys}; do
        local name=$(help-item-name $key)
        local lname=$name
        lname+="$(_param-name $key)"
        if (( $len < ${#lname} )); then len=${#lname}; fi
        local short=${help_item_short[$key]:-}
        local shortlen=${#short}
        if (( $slen < $shortlen )); then slen=$shortlen; fi
    done
    for key in ${keys}; do
        local name=$(help-item-name $key)
        local lname=$name
        lname+="$(_param-name $key)"
        printf "  %-${slen}s %-${len}s   %s\n" "${help_item_short[$key]:-}" "$lname" "${help_item_summary[$key]}"
    done
}

printf-table2() {
    local format="$1" sep="$2"; shift 2; items="$@"
    local item str1 str2 len1=0 len2=0
    for item in "${@}"; do
        str1="${item/$sep*}"
        str2="${item/*$sep}"
        if (( $len1 < ${#str1} )); then len1=${#str1}; fi
        if (( $len2 < ${#str2} )); then len2=${#str2}; fi
    done
    format=${format/\%col1/%-${len1}s}
    format=${format/\%col2/%-${len2}s}
    for item in "${@}"; do
        str1="${item/$sep*}"
        str2="${item/*$sep}"
        printf "$format" "$str1" "$str2"
    done
}
