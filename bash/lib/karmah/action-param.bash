
action-params::declare-vars() {
    # has action as key
    declare -gA action_param_name=()
    declare -gA action_param_optional=()
    # has action_id as key
    declare -gA action_param_value=()
}
# actions-params::init-module() {
#     require-modules actions
# }

add-action-param() {
    local act=$1 param=$2 summary="${3:-}"
    if [[ $act == - ]]; then
        act=$last_added_action
    fi
    if [[ $param == :* ]]; then
        action_param_optional[$act]=true
        param=${param#:}
    fi
    action_param_name[$act]=$param
}

parse-action-param() {
    # local action=$1; # TODO: action is passed as variable
    if [[ ! -v action_param_name[$action] ]]; then return; fi
    local param_name=${action_param_name[$action]}
    if ${action_param_optional[$action]:-false}; then
        if [[ -v param_value ]]; then
            $skip_debug || log-debug actions.param "setting optional param $param_name for action $action_id to \"$param_value\""
            action_param_value[$action_id]="$param_value"  # TODO: this is not really an option
        fi
    else
        if [[  -v param_value ]]; then
            $skip_debug || log-debug actions.param "setting mandatory param $param_name for action $action_id to \"$param_value\""
        else
            if [[ $# -lt 2 ]]; then
                log-error action "expected a parameter ${action_param_name[$action]} for action $action"
                action_param_value[$action_id]="$param_value" # TODO: this is not really an option
            else
                $skip_debug || log-debug actions.param "setting mandatory param $param_name for action $action_id to arg \"$param_value\""
                argparse_parse_count=2
                action_param_value[$action_id]="$2" # TODO: this is not really an option
            fi
        fi
    fi
}

set-value-from-action-param() {
    local action_id=$1 param_name=$2
    local action=${action_id/^*/}
    if [[ ! -v action_param_name[$action] ]]; then return; fi
    if [[ ${action_param_name[$action]} != $param_name ]]; then return; fi
    if [[ -v action_param_value[$action_id] ]]; then
        value="${action_param_value[$action_id]}"
        $skip_debug || log-debug actions.param "found action param $action_id:$param_name with value \"$value\""
    fi
}
