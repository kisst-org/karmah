show-actions() { list-help-items action; }

show-help-about-action() {
    local key=$1
    local item=${key/*::/}
    local type=${item/:*/}  name=${item/*:/}
    echo action $name: ${help_item_summary[$key]:-no summary}
    echo
    show-text-for-help-item $key

    declare -a table=()
    local v; for v in ${action_vars[$name]:-}; do
        v=${v/:=*/}
        table+=("$v||${action_var_summary[$name:$v]:-no summary}")
    done
    if [[ ! -z $table ]]; then
        printf "action-vars for $name:\n"
        printf-table2 "  %col1   %col2\n" "||" "${table[@]}"
    fi

    declare -a table=()
    # declare -p action_var_options
    local opt; for opt in ${action_options[$name]:-}; do
        local opts=""
        local o; for o in ${opt//_/-} ${action_option_shorts[$name:$opt]//,/ }; do
            if [[ ${#o} == 1 ]]; then
                opts+=" -$o"
            else
                opts+=" --$o"
            fi
        done
        table+=("$opts <arg>||${action_option_summary[$name:$opt]}")
    done
    if [[ ! -z $table ]]; then
        printf "\noptions for $name:\n"
        printf-table2 "  %col1   %col2\n" "||" "${table[@]}"
    fi

    if $(help-is-verbose); then
        printf "Code:\n"
        type action::$name| tail -n +2
    fi
}
