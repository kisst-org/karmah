
actions::declare-vars() {
    declare -g tmp=false
    declare -g action_list=""
    declare -gA action_module=()
    declare -gA action_uses_unknown_args=()
    declare -gA action_karmah_vars=()
    declare -gA action_param_name=()
    declare -gA action_param_optional=()
    declare -gA action_option_value=()
    declare -gA action_count_map=()
    declare -g last_added_action
    declare -g last_parsed_action_id
}

actions::init-module() {
    require-modules loggers options commands targets
    add-help-topic act action "show available actions"
    append-argparse-func parse-if-action
    append-argparse-func parse-if-action-var-option
    help_level=expert
    prepare-action-var "" varname name "the variable name"
    action_param=:varname declare-action dpav debug-print-action-var "print a variable declaration for debugging purposes"
    add-flag-option P skip-pre-actions  "do not execute any pre-actions"

    prepare-action-var -,msg,m message txt  "the text to be echoed"
    action_param=:message \
    declare-action e echo "echo an arbitrary message"
    use-action-vars - message=---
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
        use-action-vars $name $action_param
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
    log-debug actions "parsing if-action $action"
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
    if [[ ! -v action_module[$action] ]]; then
        return
    fi
    action_list+=" $action_id"
    last_parsed_action_id=$action_id
    argparse_parse_count=1
    if [[ -v action_param_name[$action] ]]; then
        local param_name=${action_param_name[$action]}
        if ${action_param_optional[$action]:-false}; then
            if [[ -v param_value ]]; then
                log-debug actions.param "setting optional param $param_name for action $action_id to \"$param_value\""
                action_var_value[param:$action_id:$param_name]="$param_value"
            fi
        else
            if [[  -v param_value ]]; then
                log-debug actions.param "setting mandatory param $param_name for action $action_id to \"$param_value\""
            else
                if [[ $# -lt 2 ]]; then
                    log-error action "expected a parameter ${action_param_name[$action]} for action $action"
                    action_var_value[param:$action_id:$param_name]="$param_value"
                else
                    log-debug actions.param "setting mandatory param $param_name for action $action_id to arg \"$param_value\""
                    argparse_parse_count=2
                    action_var_value[param:$action_id:$param_name]="$2"
                fi
            fi
        fi
    fi
    if ${action_uses_unknown_args[$action]:-false}; then
        ignore_unknown_args=true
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
    log-verbose karmah.action "running $action for ${target_name:-$target_path}"
    local v; for v in ${action_vars[$action]:-}; do
        local tmpval="${!v:-}"
        local $v="$tmpval" # TODO dirty hack
        set-action-var-value $v
    done
    local method=$(find-klass-method $karmah_klass action::$action)
    if [[ -z $method ]]; then
        action::$action
    else
        log-debug karmah.action "using klass method $method instead of normal action"
        $method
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

    declare -a table=()
    local v; for v in ${action_vars[$name]:-}; do
        v=${v/:=*/}
        table+=("$v||${action_var_summary[$name:$v]:-no summary}")
    done
    if [[ ! -z $table ]]; then
        printf "action-vars for $name:\n"
        printf-table2 "  %col1   %col2\n" "||" "${table[@]}"
    fi

    if $(help-is-verbose); then
        printf "Code:\n"
        type action::$name| tail -n +2
    fi
}
