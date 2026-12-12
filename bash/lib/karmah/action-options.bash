
action-option::declare-vars() {
    # for each action
    declare -gA action_options=()
    # for each action:option
    declare -gA action_option_shorts=()
    declare -gA action_option_summary=()
    declare -gA action_option_value=()
    # for each action:option and :option when action is not known
    declare -gA action_option_exists=()
}

action-option::init-module() {
    require-modules actions
    append-argparse-func parse-if-action-option
}

add-action-option() {
    local act=$1 opt=$2 shorts="$3" summary="${4:-}"
    if [[ $act == - ]]; then
        act=$last_added_action
    fi
    action_options[$act]+=" $opt"
    action_option_shorts[$act:$opt]="$shorts"
    action_option_summary[$act:$opt]="$summary"
    action_option_exists[$act:$opt]=true
    action_option_exists[:$opt]=true    # for checking if is option when action is not specified
}

parse-if-action-option() {
    local arg="$1"
    log-debug actions.opt "parsing if-action-option $arg"
    local key # to store in option_value
    # format is optdef[=value]
    local optdef=${arg/=*/}      # strip into optdef
    local value=${arg#$optdef}   #       and  =value
    case $arg in
        --*) optdef=${optdef#--}; key=$optdef;;
        -*)  optdef=${optdef#-} ; key=$optdef;;
        ^*)  optdef=${optdef#^} ; key=$last_parsed_action_id:$optdef;;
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
            log-verbose actions.opt "option $arg is option for action $action"
            if [[ $action != $act_or_mod ]]; then
                key=${key/$act_or_mod/$action} # change the key to use full action name
            fi
            # TODO check if this action has this option???
        elif [[ -v module_loaded[$act_or_mod] ]]; then
            log-verbose actions.opt "option $arg is option for module $act_or_mod"
            # TODO check if any action in this module has this option????
        else
            log-debug actions.opt "option $arg is not recognized as valid action-option"
            return
        fi
    elif ${action_option_exists[$opt_name]:-false}; then
        log-debug actions.opt "option $arg is generic option"
    fi
    argparse_parse_count=1
    if [[ -z $value ]]; then
        value="$2"
        argparse_parse_count=2
    else
        value=${value#=}
    fi
    log-verbose actions.opt "setting action-option $key to \"$value\""
    action_option_value[$key]="$value"
}



get-action-option-value() {
    local full_option_name=$1
    local key
    local prefix; for prefix in $action_id: $action: ${action_module[$action]}: ""; do
        local shorts=${action_option_shorts[$action:$full_option_name]:0}
        local opt; for opt in ${full_option_name} ${shorts//,/ }; do
            key=$prefix$opt
            # log-trace actions.opt "checking $key for $action_id:$full_option_name"
            if [[ -v action_option_value[$key] ]]; then
                log-debug actions.opt "found option value $key for $action_id:$full_option_name"
                echo "${action_option_value[$key]}"
                found=true # TODO ugly hack needed for set-action-var
                return
            fi
        done
    done
    log-debug actions.opt "no value found for option $action_id:$full_option_name"
}
