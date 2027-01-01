
actions::declare-vars() {
    declare -g action_list=""
    declare -gA action_module=()
    declare -gA action_short=()
    declare -gA action_summary=()
    declare -gA action_uses_unknown_args=()
    declare -gA action_count_map=()
    declare -g last_added_action
    declare -g last_parsed_action_id
}

actions::init-module() {
    require-modules loggers options commands targets debug help help-topics
    add-help-topic act action "show available actions"
    append-argparse-func parse-if-action
    help_level=expert
    # action_param=:varname \
    declare-action dpav debug-print-action-var "print a variable declaration for debugging purposes"
    add-flag-option P skip-pre-actions  "do not execute any pre-actions"
}

action-summary() { :; } # dummy function to mark summary in function body
action-vars() { :; }    # dummy function to mark vars used in function body

action::debug-print-action-var() { command::debug-print-var "$1"; }

declare-action() {
    local short=$1 name=$2 summary="${3:-}"
    last_added_action=$name
    $skip_debug || log-debug actions "declaring action: ${*}"
    if ! $(function-exists action::$name) ; then
        log-error actions "adding action $name without function action::$name in module $module"
        exit 1
    fi
    if [[ ! -z $short ]]; then
        argparse-add-short $short $name
        action_short[$name]=$short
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
    action_summary[$name]="$summary"
    if [[ -v use_action_vars ]]; then
        use-action-vars $name ${use_action_vars}
    fi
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
    $skip_debug || log-debug actions "parsing if-action $action"
    if [[ $action == *:* ]]; then
        param_value=${action/*:/}
        action=${action/:*/}
        action=${argparse_short_map[$action]:-$action}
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
    help_items_to_show+=" ${action_module[$action]}::action:$action";
    parse-action-param "$@"
    if ${action_uses_unknown_args[$action]:-false}; then
        ignore_unknown_args=true
    fi
}

run-action() {
    local action_id=$1 action=$(strip-action-prefix $1)
    action=${action/^*/}
    if ${action_already_run[$action]:-false}; then
        if [[ $1 == always:$action ]]; then
            $skip_verbose || log-verbose actions "running $action again, because of always:prefix"
        else
            $skip_verbose || log-verbose actions "skipping $action because it already has run"
            return
        fi
    fi
    action_already_run[$action]=true

    local module=${action_module[$action]:-} # This can be used in actions
    $skip_verbose || log-verbose actions "running $action for ${target_name:-$target_path}"
    local vdef; for vdef in ${action_vdefs[$action]:-}; do
        local vref pkg name mandatory default_value av_name
        split-action-vdef-into-vars $vdef
        local $av_name
        set-action-var-value $vdef
        # clear the source vars for debugging, does not work with sub-actions
        # local ${pkg//-/_}_$name ${action//-/_}_$name
    done
    local method=$(find-klass-method $karmah_klass action::$action)
    if [[ -z $method ]]; then
        action::$action
    else
        $skip_debug || log-debug actions "using klass method $method instead of normal action"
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
        $skip_verbose || log-verbose actions "skipping pre-actions $*"
    else
      run-actions "$@"
    fi
}
run-sub-actions() {
    local actions=$1 param
    local parent_actid=$action_id
    local act; for act in ${actions//,/ }; do
        if [[ $act == *:* ]]; then
            param="${act/*:/}"
            act=${act/:*/}
        fi
        local actid=$act^${parent_actid/^/_} # TODO counter for repeating same subaction
        if [[ -v param ]]; then
            echo XXX param $param for $actid
            action_param_value[$actid]="$param"
        fi
        run-action $actid
    done
}


log-from-action() { log-at-level $1 "$module.$action" "$2"; }
action-log() { log-at-level $1 "$module.$action" "$2"; }
