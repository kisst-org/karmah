
action-var::declare-vars() {
    # the list of all vars for a specific action
    declare -gA action_vars=()
    # the vars below will use $action:$varname as key
    declare -gA action_var_mandatory=()
    declare -gA action_var_prefix=()
    declare -gA action_var_default_value=()
    declare -gA action_var_summary=()
    # the vars below are "prepared", and will be used in use-action-var
    # the key is prefix:varname
    declare -gA action_var_prepared_summary=()
    declare -gA action_var_prepared_options=()
}

prepare-action-var() {
    local var=$1 shorts=$2 summary="${3:-TODO when missing}"
    if [[ ! $var == *:* ]]; then
        var=$package:$var
    fi
    action_var_prepared_summary[$var]="$summary"
    action_var_prepared_options[$var]="${shorts}"
}

use-action-vars() {
    local action=$1; vars=${2:-}
    local vdef; for vdef in ${vars//,/ }; do
        local var=${vdef/=*}
        if [[ ! $var == *:* ]]; then
            var=$package:$var
        fi
        if [[ ! -z ${action_var_prepared_options[$var]:-} ]]; then
            local options=${action_var_prepared_options[$var]}
            local summary="${action_var_prepared_summary[$var]}"
            add-action-var $action "$vdef" "$options" "$summary"
        else
            log-warn actions.var "no prepared var $var for action $action"
        fi
    done
}

# syntax: add-action-var action varname[=default] options summary
# options=-         # use varname as option
# options=-,o1,o2   # use varname and o1 and o2 as option
add-action-var() {
    local act=$1 vdef=$2 options=$3 summary="${4:-}"
    if [[ -z $act || $act == - ]]; then
        act=$last_added_action
    fi
    local varname="$vdef" prefix=$package
    # check for special case +var (mandatory) ++var (non-empty) and var=default_value
    local mandatory default_value
    case $vdef in
        ++*) varname=${vdef#++}; mandatory=++;;
        +*)  varname=${vdef#++}; mandatory=+;;
        *=*) varname=${vdef/=*/} default_value="${vdef/*=/}"
    esac
    local prefix=$package
    if [[ $varname == *:* ]]; then
        prefix=${varname/:*/}
        varname=${varname/*:/}
    fi
    action_vars[$act]+=" $varname"
    local key=$act:$varname
    action_var_summary[$key]="$summary"
    action_var_prefix[$key]=$prefix
    if [[ -v mandatory ]]; then
        action_var_mandatory[$key]=$mandatory
    fi
    if [[ -v default_value ]]; then
        action_var_default_value[$key]=$default_value
    fi
    if [[ ! -z $options && $options != - ]]; then
        if [[ $options == =* ]]; then
            options=${varname//_/-}${options#=}
        fi
        add-action-option $act $varname "$options" "$summary"
    fi
}

set-action-var-value() {
    local vardef=$1
    local varname=${vardef/=*/}
    local found=false
    log-trace action.var "looking for action-var $varname"
    local value=$(get-action-param-value $action_id $varname)
    if [[ -z $value ]]; then
        value=$(get-action-option-value $varname)
    fi
    if [[ ! -z $value ]]; then
        found=true
    elif [[ ! -z $(get-action-var-from-env $varname) ]]; then
        value="$(get-action-var-from-env $varname)"
        found=true
    else
        local varnames prefix=${action_var_prefix[$action:$varname]//-/_}
        varnames+=" ${action//-/_}_$varname"
        varnames+=" ${prefix}_$varname"
        varnames+=" $varname"
        varnames+=" default_${action//-/_}_$varname"
        varnames+=" default_${prefix}_$varname"
        varnames+=" default_$varname"
        local vn; for vn in $varnames; do
        if [[ -v $vn ]]; then
            value="${!vn}"
            found=true
            break
        fi
        done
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
    local name=${1}
    local prefix=${action_var_prefix[$action:$name]}
    local v; for v in ${action}_${name} ${prefix}_${name} ${name}; do
        local envvar=KARMAH_VAR_${v//-/_}
        if [[ -v ${envvar} ]]; then
            echo ${!envvar}
            return
        fi
    done
}
