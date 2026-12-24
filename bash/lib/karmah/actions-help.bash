show-actions() { list-help-items action; }

show-help-about-action() {
    local key=$1 
    local item=${key/*::/}
    local type=${item/:*/}  act=${item/*:/}
    echo action $act: $(calc-action-summary $act)
    echo
    show-text-for-help-item $key

    declare -a table=()
    local vdef; for vdef in ${action_vdefs[$act]:-}; do
        local vref pkg name mandatory default_value av_name
        split-action-vdef-into-vars $vdef
        table+=("${av_name#av_}||${action_vref_summary[$vref]:-no summary}")
    done
    if [[ ${#table} != 0 ]]; then
        printf "action-vars for $act:\n"
        printf-table2 "  %col1   %col2\n" "||" "${table[@]}"
    fi

    declare -a table_opts=()
    local prefixes="-"
    if $(help-is-verbose); then prefixes="-$act: -@p: -"; fi
    if $(help-is-debug) && [[ -v action_short[$act] ]]; then 
        prefixes="-$act: -${action_short[$act]}: -@p: -"; 
    fi
    local prefix; for prefix in ${prefixes[@]}; do
        local vdef; for vdef in ${action_vdefs[$act]:-}; do
            local vref pkg name mandatory default_value av_name
            split-action-vdef-into-vars $vdef
            local arg="..."
            local vopts=${action_vref_options[$vref]:-}
            local dash="-" first_opt last_opt
            local lst="" sep=""
            local o; for o in ${vopts//,/ }; do
                if ${action_option_is_flag[$o]:-false}; then arg=""; fi
                if [[ ${#o} == 1 ]]; then  dash=""; fi
                lst+="$sep${dash}${prefix//@p/$pkg}$o"
                sep=", "
                : ${first_opt:=$o}
                last_opt=$o
            done
            if [[ ! -z $lst ]]; then
                table_opts+=("$lst $arg||override ${action_vref_summary[$vref]}")
            fi
        done
    done
    if [[ ${#table_opts} != 0 ]]; then
        printf "\naction-options for $act:\n"
        printf-table2 "  %col1   %col2\n" "||" "${table_opts[@]}"
        printf "\nInstead of [<package>:] prefix, one can also prefix with action name or action_id, e.g.\n"
        printf "  --${act}:$first_opt\n"
        printf "  --${act}^1:$last_opt\n"
        if [[ -v action_short[$act] ]]; then
            printf "or use the short name of the action, e.g.\n"
            printf "   --${action_short[$act]}:$first_opt\n"
        fi
    fi
    if $(help-is-trace); then
        printf "Code:\n"
        type action::$act| tail -n +2
    fi
}

show-all-actions-in-module() {
    local mod=$1
    local actions="$(calc-all-actions-in-module $mod)"
    if [[ -z $actions ]]; then return; fi
    echo actions:
    local a; for a in $actions; do
        printf "  %-5s %-20s %s\n" "${action_short[$a]:-}" $a "$(calc-action-summary $a)"
    done
}

show-help-about-topic-action() {
    printf "All available actions:"
    local act; for act in $(printf "%s\n" "${!action_module[@]}" | sort); do
        printf "  %-6s %-30s %s\n" "${action_short[$act]:-}" $act "${action_summary[$act]:-no summary}"
    done
}
