
action-var::declare-vars() {
    # the list of all vars for a specific action
    declare -gA action_vars=()
    # the vars below will use $action:$varname as key
    declare -gA action_var_mandatory=()
    declare -gA action_var_summary=()
    # the vars below are "prepared", and will be used in use-action-var
    # the key is only a varname
    declare -gA action_var_prepared_summary=()
    declare -gA action_var_prepared_options=()
}

prepare-action-var() {
    local shorts=$1 var=$2 summary="${3:-TODO when missing}"
    action_var_prepared_summary[$var]="$summary"
    action_var_prepared_options[$var]="${shorts}"
}

use-action-vars() {
    local action=$1; vars=${2:-}
    local vdef; for vdef in ${vars//,/ }; do
        local varname=${vdef/=*}
        if [[ -v action_var_prepared_options[$varname] ]]; then
            local options=${action_var_prepared_options[$varname]}
            local summary="${action_var_prepared_summary[$varname]}"
            add-action-var $action "$vdef" "$options" "$summary"
        else
            log-warn actions.var "unprepared var $varname for action $action"
        fi
    done
}
# set-action-var-default   prompt "do you want to continue, yes or no?"

# syntax: add-action-var action varname[=default] options summary
# options=-         # use varname as option
# options=-,o1,o2   # use varname and o1 and o2 as option
add-action-var() {
    local act=$1 vdef=$2 options=$3 summary="${4:-}"
    local varname="$vdef"
    if [[ -z $act || $act == - ]]; then
        act=$last_added_action
    fi
    varname=$vdef
    # check for special case +var (mandatory) and var=default_value
    if [[ $vdef == +* ]]; then
        varname=${vdef/+/}
        action_var_mandatory[$act:$varname]=true
    elif [[ $vdef == *=* ]]; then
        varname=${vdef/=*/}
        action_option_value[default:$varname]="${vdef/*=/}"  # TODO: this is not really an option
    fi
    action_vars[$act]+=" $varname"
    # TODO add-action-option $varname "$options" "$summary"
    action_var_summary[$act:$varname]="$summary"
}

set-action-var-value() {
    local vardef=$1
    local varname=${vardef/=*/}
    local key value found=false
    # TODO prefix param
    local prefix; for prefix in param:$action_id: $action_id: $action: ${action_module[$action]}: ""; do
        local opt; for opt in ${varname} ${action_var_options[$action:$varname]:-}; do
            key=$prefix$opt
            if [[ -v action_option_value[$key] ]]; then
                value=${action_option_value[$key]}
                found=true
                log-debug actions.var "found $key"
                break 2
            fi
        done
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
