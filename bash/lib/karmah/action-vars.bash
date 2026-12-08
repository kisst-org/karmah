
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
    local action=$1; vars=${2:-}
    local vdef; for vdef in ${vars//,/ }; do
        local varname=${vdef/=*}
        local shorts=${action_var_short_options[$varname]}
        local arg="${action_var_arg[$varname]}"
        local summary="${action_var_summary[$varname]}"
        add-action-var $action "$vdef" "$arg" "$shorts" "$summary"
    done
}
# set-action-var-default   prompt "do you want to continue, yes or no?"

# TODO: migration function, can  be removed if all users are migrated
use-karmah-var() { :; }
add-karmah-var() {
    # no action is passed so in old code this must be directly after declare-action
    local short=$1 vdef=$2 arg=$3 summ=$4
    add-action-var - $vdef $arg $short $summ
}

add-action-var() {
    local act=$1 vdef=$2 arg=$3 shorts=$4 summary="${5:-}"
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
        action_var_value[$act::default:$varname]="${vdef/*=/}"
    fi
    # TODO, a var can be added many times
    # action_vars[$act]+=$(iif-unique-in-list $varname ${action_vars[$act]:-})
    action_vars[$act]+=" $varname"
    local opt_name=${varname//_/-}
    local opt; for opt in $opt_name ${shorts/,/ }; do
        action_option_vars[$act:$opt]="$varname"
        action_option_vars[:$opt]+=" $varname"
        # TODO add-help-item "" $opt action-option:${opt} "$arg" "set action-var $varname"
    done
    add-help-item "" $varname action-var:${varname} "" "$summary"
}

parse-if-action-var-option() {
    local arg=${1#-}
    if [[ ${#arg} > 1 ]]; then
        arg=${arg#-}
        if [[ $1 != --$arg ]]; then return; fi
    fi
    if [[ $arg == $1 ]]; then return 0; fi  # not an argument starting with -
    local option=${arg/=*/}
    local value=${arg/*=/}
    local option_name=${option/*:/}
    local act_id=${option/:*/}
    local varnames prefix act action
    if [[ $act_id == $option ]]; then
        # --opt
        varnames=${action_option_vars[:$option_name]:-}
        prefix=""
    else
        act=${act_id/^*/}
        action=${argparse_short_map[$act]:-$act}
        varnames=${action_option_vars[$action:$option_name]:-}
        if [[ $act_id == $act ]]; then
            # --act:opt
            prefix=$action
        else
            # --act^id:opt
            prefix=$action^${act_id/*^/}
        fi
    fi
    if [[ -z $varnames ]]; then return; fi
    argparse_parse_count=1
    if [[ $value == $arg ]]; then
        value=$2
        argparse_parse_count=2
    fi
    local v; for v in $varnames; do
        action_var_value[$prefix:$v]="$value"
    done
}

set-action-var-value() {
    local vardef=$1
    local varname=${vardef/:=*/}
    local action=${action_id/^*/}
    if [[ -z ${action_option_vars[$action:${varname//_/-}]:-} ]]; then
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
