
action-var::declare-vars() {
    # the list of all vars for a specific action
    declare -gA action_vars=()
    declare -g last_added_action
    # the vars below will use $action:$varname as key
    declare -gA action_var_mandatory=()
    declare -gA action_var_value=()
    declare -gA action_var_options=()
    declare -gA action_var_summary=()
    declare -gA action_var_arg=()
    declare -gA action_var_options=()
    declare -gA action_option_exists=()
    # the vars below are "prepared", and will be used in use-action-var
    # the key is only a varname
    declare -gA action_var_prepared_summary=()
    declare -gA action_var_prepared_arg=()
    declare -gA action_var_prepared_options=()
}

prepare-action-var() {
    local shorts=$1 var=$2 arg=$3 summary="${4:-TODO when missing}"
    action_var_prepared_summary[$var]="$summary"
    action_var_prepared_arg[$var]="$arg"
    action_var_prepared_options[$var]="${shorts}"
}

use-action-vars() {
    local action=$1; vars=${2:-}
    local vdef; for vdef in ${vars//,/ }; do
        local varname=${vdef/=*}
        local shorts=${action_var_prepared_options[$varname]}
        local arg="${action_var_prepared_arg[$varname]}"
        local summary="${action_var_prepared_summary[$varname]}"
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

# add-action-var action varname[=default] arg options summary
# options=-         # use varname as option
# options=-,o1,o2   # use varname and o1 and o2 as option
add-action-var() {
    local act=$1 vdef=$2 arg=$3 options=$4 summary="${5:-}"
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
    action_vars[$act]+=" $varname"
    local opt; for opt in ${options//,/ }; do
        if [[ $opt == - ]]; then opt=${varname//_/-}; fi
        action_var_options[$act:$varname]+=" $opt"
        action_option_exists[$opt]=true
    done
    action_var_summary[$act:$varname]="$summary"
}

parse-if-action-var-option() {
    local arg="$1"
    log-debug actions.var "parsing if-action-var $arg"
    local key # to store in option_value
    # format is optdef[=value]
    local optdef=${arg/=*/}      # strip into optdef
    local value=${arg#$optdef}   #       and  =value
    case $arg in
        --*) optdef=${optdef#--}; key=$optdef;;
        -*)  optdef=${optdef#-} ; key=$optdef;;
        ^*)  optdef=${optdef#^} ; key="TODO";; #$action_last_parsed;;
        *)   return;;
    esac
    # format is [(module|act[^id]):]optname
    local opt_name act_or_mod
    case $optdef in
        *^*:*) opt_name=${optdef/*:}; act_or_mod=${optdef/^*/}; act_id=${optdef/:*/};;
        *:*)   opt_name=${optdef/*:}; act_or_mod=${optdef/:*/};;
        *)     opt_name=$optdef;
    esac
    if [[ -v act_or_mod ]]; then  # check if valid action or module
        local action=${argparse_short_map[$act_or_mod]:-$act_or_mod}
        if   [[ -v action_module[$action] ]]; then
            log-verbose actions.var "option $arg is option for action $action"
            if [[ $action != $act_or_mod ]]; then
                key=${key/$act_or_mod/$action} # change the key to use full action name
            fi
            # TODO check if this action has this option???
        elif [[ -v module_loaded[$act_or_mod] ]]; then
            log-verbose actions.var "option $arg is option for module $act_or_mod"
            # TODO check if any action in this module has this option????
        else
            log-debug actions.var "option $arg is not recognized as valid action-option"
            return
        fi
    elif ${action_option_exists[$opt_name]}; then
        log-debug actions.var "option $arg is generic option"
    fi
    argparse_parse_count=1
    if [[ -z $value ]]; then
        value="$2"
        argparse_parse_count=2
    else
        value=${value#=}
    fi
    log-verbose actions.var "setting action-var-option $key to \"$value\""
    action_option_value[$key]="$value"

}

set-action-var-value() {
    local vardef=$1
    local varname=${vardef/=*/}
    local key value found=false
    local prefix; for prefix in $action_id: $action: ${action_module[$action]}: ""; do
        local opt; for opt in ${action_var_options[$action:$varname]:-}; do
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
