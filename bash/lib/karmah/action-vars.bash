
action-var::declare-vars() {
    # the list of all vars for a specific action
    declare -gA action_vars=()
    # the vars below will use $action:$varname as key
    declare -gA action_var_mandatory=()
    declare -gA action_var_summary=()
    # the vars below are "prepared", and will be used in use-action-var
    # the key is module:varname
    declare -gA action_var_prepared_summary=()
    declare -gA action_var_prepared_options=()
}

prepare-action-var() {
    local shorts=$1 var=$2 summary="${3:-TODO when missing}"
    action_var_prepared_summary[$module:$var]="$summary"
    action_var_prepared_options[$module:$var]="${shorts}"
}

use-action-vars() {
    local action=$1; vars=${2:-}
    local vdef; for vdef in ${vars//,/ }; do
        local varname=${vdef/=*}
        local modules="$module ${module_parent[$module]:-}"
        if [[ $varname == *:* ]]; then # explicit module:varname
            modules=${varname/:*/}
            varname=${varname/*:/}
        fi
        local found=false
        local mod; for mod in $modules; do
            if [[ ! -z ${action_var_prepared_options[$mod:$varname]:-} ]]; then
                local options=${action_var_prepared_options[$mod:$varname]}
                local summary="${action_var_prepared_summary[$mod:$varname]}"
                add-action-var $action "$vdef" "$options" "$summary"
                found=true
            fi
        done
        if ! $found; then
            log-warn actions.var "unprepared var $varname for action $action in modules $modules"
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
    if [[ ! -z $options && $options != - ]]; then
        if [[ $options == =* ]]; then
            options=${varname//_/-}${options#=}
        fi
        add-action-option $act $varname "$options" "$summary"
    fi
    action_var_summary[$act:$varname]="$summary"
}

set-action-var-value() {
    local vardef=$1
    local varname=${vardef/=*/}
    local default_varname=default_$varname
    local found=false
    local value=$(get-action-param-value $action_id $varname)
    if [[ -z $value ]]; then
        value=$(get-action-option-value $varname)
    fi
# echo XXX $action_id, $varname, val=$value
    log-debug action.var "setting action-var $varname"
    if [[ ! -z $value ]]; then
        found=true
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
