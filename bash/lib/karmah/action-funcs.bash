# functions to support lookup into the code

calc-all-sorted-actions() { printf "%s\n" ${!action_module[@]}|sort; }
calc-all-actions-in-module() {
    local mod=$1
    local a; for a in $(calc-all-sorted-actions); do
        if [[ $mod == ${action_module[$a]} ]]; then
            echo -n "$a "
        fi
    done
}

calc-action-summary() {
    local act=$1
    if [[ ! -z ${action_summary[$act]:-} ]]; then
        echo ${action_summary[$act]}
    else
        type action::$act | grep "^ *action-summary " | \
        sed -e 's/^ *action-summary *//' -e 's/;$//' -e 's/^"//' -e 's/"$//'
    fi
}

calc-action-vars() {
    local act=$1
    if [[ ! -z ${action_vars[$act]:-} ]]; then
        echo ${action_vars[$act]}
    fi
    type action::$act | grep "^ *action-vars " | sed -e 's/^ *action-vars *//' -e 's/;$//' -e 's/,/ /g'
}
