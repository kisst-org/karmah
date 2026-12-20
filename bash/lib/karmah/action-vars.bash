
action-var::declare-vars() {
    # the list of all vars for a specific action
    declare -gA action_avrefs=()
    # key: avref
    declare -gA action_varref_varname=()
    declare -gA action_varref_mandatory=()
    declare -gA action_varref_default_value=()
    declare -gA action_varref_summary=()
    declare -gA action_varref_optref=()
}

declare-action-varref() {
    local varref$1 vdef=${2#av_} options="$3" summary="$4" # ${4:-TODO when missing}"
    local mandatory default_value
    case $vdef in
        ++*) varname=${vdef#++}; mandatory=++;;
        +*)  varname=${vdef#++}; mandatory=+;;
        *=*) varname=${vdef/=*/} default_value="${vdef/*=/}"
    esac
    varname=${varname#av_}
    if [[ ! $varref == - ]]; then
        varref=$package:$varname
    fi
    action_varref_varname[$varref]="$varname"
    action_varref_summary[$varref]="$summary"
    if [[ ! -z $options && $options != - ]]; then
        local optref=$actref # TODO other??
        action_varref_optref[$varref]=$optref
        declare-action-option $optref "$options" "override $summary"
    fi
    if [[ -v mandatory ]]; then
        action_varref_mandatory=$mandatory
    fi
    if [[ -v default_value ]]; then
        action_varref_default_value="$default_value"
    fi
}

use-action-varrefs() {
    local action=$1; vrefs=${2:-}
    if [[ $act == - ]]; then
        act=$last_added_action
    fi
    local vdef; for vdef in ${vrefs//,/ }; do
        local ref=${vdef/=*}
        if [[ -v action_varref_varname[$ref] ]]; then
            action_varrefs[$act]+=" $ref"
        else
            log-warn actions.var "invalid varref $varref for use in action $action"
            return
        fi
        # TODO: use ref=default_value????
    done
}

add-action-var() {
    local act=$1 varname=$2 options=$3 summary="${4:-}"
    if [[ -z $act || $act == - ]]; then
        act=$last_added_action
    fi
    local varref=$act:${varname//=*/}
    prepare-action-varref $varref $varname "$options" "$summary"
    use-action-varrefs $act $varref
}

set-action-varref-value() {
    local varref=$1
    if [[ ! -v action_varref_varname ]]; then
        log-error actions.var "unknown varref $varref for action $action"
        return
    fi
    local varname=${action_varref_varname}
    # local found=false
    log-debug actions.var "looking for action-var $varname"
    local value
    set-value-from-action-param  $action_id  $varname
    set-value-from-action-option $action_id  ${action_varref_optref[$varref]:-}
    set-value-from-possible-vars $action_id  $varref
    if [[ -v value ]]; then
        log-verbose action.var "setting action-var $varname to \"$value\""
        read $varname <<<"$value"
    else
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
}

set-value-from-possible-vars() {
    if [[ -v value ]]; then return; fi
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
            log-debug actions.var "found action-var $vn=$value"
            return
        fi
    done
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
