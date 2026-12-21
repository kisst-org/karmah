
action-var::declare-vars() {
    # the list of all vars for a specific action
    declare -gA action_vardefs=()
    # key: ref
    declare -gA action_varref_summary=()
    declare -gA action_varref_optref=()

    declare -gA action_varref_mandatory=()
    declare -gA action_varref_default_value=()
}

split-action-vdef-into-vars() {
    local vdef="$1"
    pkg=${vdef/:*/} name=${vdef/*:/} 
    case $vdef in
        ++*:*) pkg=${pkg#++}; mandatory=++;;
        +*:*)  pkg=${pkg#+};  mandatory=+;;
        *:*=*) default_value="${name/*=/}"; name=${name/=*/};;
        *:*) : ;; # valid format
        *)
            log-warn actions.var "action-var should be in format pkg:name, will ignore $ref"
            return;;
    esac
    ref=$pkg:$name
    local varname=${pkg//-/_}_$name
}

prepare-action-varref() {
    # TODO: check for changes in varname, options or summary
    local ref="$1" options="${2:-}" summary="${3:-}" 
    if [[ ! -z "$summary" ]]; then
        if [[ "${action_varref_summary[$ref]:-}" != "$summary" ]]; then
            log-warn actions.var "change in $ref summary to $summary"
        fi
    else
        action_varref_summary[$ref]="$summary"
    fi
    if [[ ! -z $options && $options != - ]]; then
        local optref=$ref # TODO other??
        action_varref_optref[$ref]=$optref
        options=${options//@p/$pkg}
        options=${options//@n/$name}
        options=${options//@v/$varname}
        declare-action-option $optref "${options//_/-}" "override $summary"
        if [[ ! -v action_varref_optref[$ref] && ! -z $options ]]; then
            action_varref_optref[$ref]="$options"
        fi
    fi
}

add-action-var() {
    local action=$1 vdef="$2" options="${3:-}" summary="${4:-}" 
    # the following local vars will be defined in split-...-into-vars
    local ref pkg name varname mandatory default_value
    split-action-vdef-into-vars "$vdef"
    prepare-action-varref $ref "$options" "$summary"
}

use-action-var() {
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
