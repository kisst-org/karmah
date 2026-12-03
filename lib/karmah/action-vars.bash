
action-var::declare-vars() {
    declare -gA action_vars=()
    declare -gA action_var_mandatory=()
    declare -gA action_option_vars=()
    declare -gA action_var_value=()
    declare -g last_added_action

    # These vars are prepared, and will be used when use-action-var
    declare -gA action_var_summary=()
    declare -gA action_var_arg=()
    declare -gA action_var_short_options=()
}

prepare-action-var() {
    local shorts=$1 var=$2 arg=$3 summary="${4:-TODO when missing}"
    action_var_summary[$var]="$summary"
    action_var_arg[$var]="$arg"
    action_var_short_options[$var]="${shorts}"
}

use-action-vars() {
    local vdef; for vdef in ${*/,/ }; do
        local varname=${v/+/}
        varname=${varname/=*}
        local shorts=${action_var_short_options[$varname]}
        local arg="${action_var_arg[$varname]}"
        local summary="${action_var_summary[$varname]}"
        add-action-var "$shorts" "$vdef"
    done
}
# set-action-var-default   prompt "do you want to continue, yes or no?"

add-action-var() {
    local shorts=$1 vdef=$2 arg=$3 summary="${4:-}"
    local act=$last_added_action varname="$vdef"
    # check for special case +var (mandatory) and var=default_value
    if [[ $vdef == +* ]]; then
        varname=${vdef/+/}
        action_var_mandatory[$act:$varname]=true
    elif [[ $vdef == *=* ]]; then
        varname=${vdef/=*/}
        action_var_value[$act::default:$varname]="${vdef/*=/}"
    fi
    action_vars[$act]+=" $varname"
    local opt_name=${varname//_/-}
    local opt; for opt in $opt_name ${shorts/,/ }; do
        action_option_vars[$act:$opt]="$varname"
        action_option_vars[:$opt]+=" $varname"
    done
    # add-help-item "" --$opt_name $name action-var:--${opt_name} "$arg" "$summary"
}

parse-if-action-var-option() {
    local arg=${1#--}
    if [[ $arg == $1 ]]; then return 0; fi  # not an argument starting with -
    local option_name=${arg/=*/}
    # --kube-get:ns --ns --namespace -kg:n? -n
    local set_global_scope=false set_action_scope=false set_actid_scope=true
    local act_id=${option_name/:*/}
    if [[ $act_id == $option_name ]]; then # no --opt:...
        set_global_scope=true set_action_scope=true
        act_id=${current_parsed_action_id:-none} # TODO: will this work?
    else
        option_name=${option_name/*:/}
    fi
    local action=${act_id/^*/}
    if [[ $act_id == $action ]]; then # no --act^1:...
        set_action_scope=true
    fi
    local varname=${action_option_vars[$action:$option_name]:-}
    if [[ -z $varname ]]; then
        varname=${action_option_vars[:$option_name]:-}
        set_actid_scope=false
        set_action_scope=false
        log-info action.var "alternative vars for option $1: $varname"
    fi
    # echo XXX $action:$option_name result=$varname
    if [[ -z $varname ]]; then return; fi
    local value=${arg/*=/}
    argparse_parse_count=1
    if [[ $value == $arg ]]; then
        value=$2
        argparse_parse_count=2
    fi
    local v; for v in $varname; do
        echo setting v:$v=$value XXX
        action_var_value[$act_id:$v]="$value"
        if $set_actid_scope;  then action_var_value[$action:$v]="$value"; fi
        if $set_action_scope; then action_var_value[$action:$v]="$value"; fi
        if $set_global_scope; then action_var_value[:$v]="$value"; fi
    done
}

set-action-var-value() {
    local vardef=$1
    local varname=${vardef/:=*/}
    local action=${action_id/^*/}
    if [[ -z ${action_option_vars[$action:$varname]:-} ]]; then
        log-error action "code refers to unknown action-var $varname for action $action"
        exit 1
    fi
    local value found=false
    local key; for key in $action_id:$varname $action:$varname :$varname; do
        if [[ -v action_var_value[$key] ]]; then
            value=${action_var_value[$key]}
            found=true
            log-trace actions.var "found $key"
            break
        fi
    done
    local default_varname=default_$varname
    log-debug action.var "setting action-var $varname"
    if $found; then :
    elif [[ ! -z $(get-action-var-from-env $varname) ]]; then
        value="$(get-action-var-from-env $varname)"
        found=true
    elif [[ -v $varname ]]; then
        value="${!varname}"
        found=true
    elif [[ -v $default_varname ]]; then
        value="${!default_varname}"
        found=true
    # else
    #     value="$default"
    #     found=true
    fi
    if ! $found; then
        if ${action_var_mandatory[$act:$varname]:-false}; then
            log-warn action.var "mandatory action-var $varname for action $action is empty"
            # exit 1 # TODO, should it be possible to enable this
        else
            value="${vardef/*:=/}"
            if [[ $value == $vardef ]]; then
                # there is no := construction
                value=""
            fi
        fi
    fi
    log-debug action.var "setting action-var $varname to \"$value\""
    read $varname <<<"$value"
    # could also be declare -g $varname="$value"   or   eval $varname="$value"
}

get-action-var-from-env() {
    local name=${1^^}
    local result=""
    local varname=${name/*:/}
    local v; for v in $varname ${module^^}__$varname; do
        local env_varname=KARMAH_VAR_${v//-/_}
        result=${!env_varname:-$result}
    done
    echo $result
}
