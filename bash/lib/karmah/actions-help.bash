show-actions() { list-help-items action; }

show-help-about-action() {
    local key=$1 
    local item=${key/*::/}
    local type=${item/:*/}  act=${item/*:/}
    echo action $act: $(calc-action-summary $act)
    echo
    show-text-for-help-item $key

    declare -a table=() table_opts
    local vdef; for vdef in ${action_vdefs[$act]:-}; do
        local vref pkg name mandatory default_value av_name
        split-action-vdef-into-vars $vdef
        table+=("${av_name#av_}||${action_vref_summary[$vref]:-no summary}")
        local vopts=${action_vref_options[$vref]:-}
        local opts="" sep=""
        local o; for o in ${vopts//,/ }; do
            if [[ ${#o} == 1 ]]; then
                opts+="$sep-$o"
            else
                opts+="$sep--$o"
            fi
            sep=","
        done
        table_opts+=("$opts <arg>||override ${action_vref_summary[$vref]}")
    done
    if [[ ${#table} != 0 ]]; then
        printf "action-vars for $act:\n"
        printf-table2 "  %col1   %col2\n" "||" "${table[@]}"
    fi
    if [[ ${#table_opts} != 0 ]]; then
        printf "\naction-options for $act:\n"
        printf-table2 "  %col1   %col2\n" "||" "${table_opts[@]}"
    fi

    if $(help-is-verbose); then
        printf "Code:\n"
        type action::$name| tail -n +2
    fi
}

show-all-actions-in-module() {
    local mod=$1
    local actions="$(calc-all-actions-in-module $mod)"
    if [[ -z $actions ]]; then return; fi
    echo actions:
    local a; for a in $actions; do
        printf "  %-5s %-20s %s\n" "${action_short[$a]}" $a "$(calc-action-summary $a)"
    done
}

show-help-about-topic-action() {
    printf "All available actions:"
    local act; for act in $(printf "%s\n" "${!action_module[@]}" | sort); do
        printf "  %-6s %-30s %s\n" "${action_short[$act]:-}" $act "${action_summary[$act]:-no summary}"
    done
}
