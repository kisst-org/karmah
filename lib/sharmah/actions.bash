
actions::declare-vars() {
    declare -g tmp=false
    declare -g action_list=""
    declare -gA action_module=()
    declare -gA action_uses_unknown_args=()
    declare -gA action_karmah_vars=()
    declare -gA action_param_name=()
    declare -gA action_param_value=()
    declare -gA action_param_optional=()
    declare -gA action_option_value=()
    declare -gA action_count_map=()
}

actions::init-module() {
    add-help-topic act action "show available actions"
    append-argparse-func parse-if-action
    append-argparse-func parse-if-action-var-option
    help_level=expert
    action_param=var declare-action dpav debug-print-action-var "print a variable declaration for debugging purposes"
    add-flag-option P skip-pre-actions  "do not execute any pre-actions"

    prepare-action-var message=default-echo-message txt m,msg  "the text to be echoed"
    action_param=:message declare-action e echo "echo an arbitrary message"
}

action::debug-print-action-var() { command::debug-print-var "$1"; }
action::echo() {
    echo $message
    action_already_run[echo]=false # will be asked again if ask is run multiple times
}

add-action-karmah-vars() { local act=$1; shift; prepare-action-vars-for-actions "$*" $act; }
set-action-karmah-vars() { local act=$1; shift; set-karmah-vars-for-actions "$*" $act; }
prepare-action-vars-for-actions() {
    local vars=$1 actions=$2
    if [[ $vars == "declared-module-vars" ]]; then
        vars=""
        local v; for v in ${karmah_var_list}; do
            if [[ ${karmah_var_module[$v]} == $module ]]; then
                vars+=" $v"
            fi
        done
    fi
    local a; for a in ${actions//,/ }; do
       action_karmah_vars[$a]+=" ${vars//,/ }"  # TODO: does not work with spaces, e.g. prompts
    done
}
set-karmah-vars-for-actions() {
    local vars="$1" actions="$2"
    local a; for a in ${actions//,/ }; do
        action_karmah_vars[$a]="${vars//,/ }"
    done
}

declare-action() {
    local short=$1 name=$2 summary="$3" vars="${4:-}"
    last_added_action=$name
    log-trace karmah.action "adding action: ${@}"
    if ! $(function-exists action::$name) ; then
        log-error karmah.action "adding action $name without function action::$name in module $module"
        exit 1
    fi
    if [[ $vars == set-vars:* ]]; then
        set-karmah-vars-for-actions "${vars#set-vars:}" $name
    else
        prepare-action-vars-for-actions "${use_karmah_vars:-declared-module-vars}" $name
        prepare-action-vars-for-actions "${vars#add-vars:}" $name
    fi
    if [[ ! -z $short ]]; then
        argparse-add-short $short $name
    fi
    action_module[$name]=$module
    if [[ ! -z ${action_param:-} ]]; then
        if [[ $action_param == :* ]]; then
            action_param=${action_param#:}
            action_param_optional[$name]=true
        fi
        action_param_name[$name]=${action_param}
        add-action-var $name "$action_param" "value" "" "no-summary"
        # use-action-vars $name $action_param
    fi
    add-help-item "$short" $name action:$name "${action_param:-}" "$summary"
    use-action-vars $name ${use_action_vars:-}
}

strip-action-prefix() {
    local action=$1
    case $action in
        always:*) echo ${action#always:} ;;
        *)        echo $action;;
    esac
}

parse-if-action() {
    local action=$(strip-action-prefix $1)
    local action_id=$action param_value
    unset param_value
    if [[ $action == *:* ]]; then
        param_value=${action/*:/}
        action=${action/:*/}
        action_id=$action
    fi
    if [[ $action == *^* ]]; then
        action=${action/^*/}
    else
        id=${action_count_map[$action]:-1}
        action_id=$action^$id
        action_count_map[$action]=$((id+1))
    fi
    if [[ ! -z ${action_module[$action]:-} ]]; then
        action_list+=" $action_id" # keep the prefix
        argparse_parse_count=1
        local param_name=${action_param_name[$action]:-}
        local param_optional=${action_param_optional[$action]:-false}
        if [[ -v param_value && $param_optional == true ]]; then
            action_param_value[$action]=$param_value
        elif [[ ! -z ${param_name} ]]; then
            if [[ $# -lt 2 ]]; then
                log-error action "expected a parameter ${action_param_name[$action]} for action $action"
            else
                argparse_parse_count=2
                action_param_value[$action]=$2
            fi
        fi
        if ${action_uses_unknown_args[$action]:-false}; then
            ignore_unknown_args=true
        fi
    fi
}

run-action() {
    local action_id=$1 action=$(strip-action-prefix $1)
    action=${action/^*/}
    if ${action_already_run[$action]:-false}; then
        if [[ $1 == always:$action ]]; then
            log-verbose karmah.action "running $action again, because of always:prefix"
        else
            log-verbose karmah.action "skipping $action because it already has run"
            return
        fi
    fi
    action_already_run[$action]=true

    local module=${action_module[$action]:-} # This can be used in actions
    local params=${action_param_value[$action]:-}
    if [[ ! -z ${params} ]]; then
        log-verbose karmah.action "running $action for ${target_name:-$target_path} with params $params"
    else
        log-verbose karmah.action "running $action for ${target_name:-$target_path}"
    fi
    local v; for v in ${action_vars[$action]:-}; do
        local $v
        set-action-var-value $v
    done
    if [[ ! -z ${action_param_name[$action]} ]]; then
        local varname=${action_param_name[$action]}
        local val=${action_param_value[$action]}
        log-debug action.var "setting action-var from param $varname to \"$val\""
        read $varname <<<"$val"
    fi
    local method=$(find-klass-method $karmah_klass action::$action)
    if [[ -z $method ]]; then
        action::$action $params
    else
        log-debug karmah.action "using klass method $method instead of normal action"
        $method $params
    fi
}

run-actions() {
    declare -a actions=${@}
    local abort_actions=false
    local act; for act in ${actions//,/ }; do
        run-action $act
        if $abort_actions; then
            return # TODO: should this be non 0 return code?
        fi
    done
}
run-pre-actions() {
    if $(get-option-value skip-pre-actions false); then
        log-verbose karmah.action "skipping pre-actions $*"
    else
      run-actions "$@"
    fi
}

show-actions() { list-help-items action; }

log-from-action() { log-at-level $1 "$module.$action" "$2"; }
action-log() { log-at-level $1 "$module.$action" "$2"; }

show-help-about-action() {
    local key=$1
    local item=${key/*::/}
    local type=${item/:*/}  name=${item/*:/}
    echo action $name: ${help_item_summary[$key]:-no summary}
    echo
    show-text-for-help-item $key
    # type action::$name| grep run-actions

    printf "karmah-vars for $name:\n"
    local keys=""
    local v; for v in ${action_karmah_vars[$name]}; do
        v=${v/:=*/}
        local opt=${v//_/-}
        keys+=" ${karmah_var_module[$v]}::karmah-var:--${opt}"
        if [[ ! -z ${option_fallback[$opt]:-} ]]; then
            echo fallback\(s\) for $v are ${option_fallback[$opt]}
        fi
    done
    show-help-items $keys

    if $(help-is-verbose); then
        printf "Code:\n"
        type action::$name| tail -n +2
    fi
}
