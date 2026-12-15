
action-option::declare-vars() {
    # for each action
    declare -gA action_options=()
    # for each action:option
    declare -gA action_option_shorts=()
    declare -gA action_option_prefix=()
    declare -gA action_option_summary=()
    # keys  option shorts
    declare -gA action_option_exists=()
    declare -gA action_option_is_flag=()
    # keys action_id:option action:option prefix:option and option
    declare -gA action_option_value=()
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
    local is_flag=false
    if [[ $shorts == %* ]]; then
        is_flag=true
        shorts=${shorts#%}
    fi
    local prefix=$package
    if [[ $opt == *:* ]]; then
        prefix=${opt/:*/}
        opt=${opt/*:/}
    fi
    action_options[$act]+=" $opt"
    action_option_shorts[$act:$opt]="$shorts"
    action_option_summary[$act:$opt]="$summary"
    local o; for o in $opt ${shorts//,/ }; do
        action_option_exists[$o]=true
        action_option_is_flag[$o]=$is_flag
    done
}

parse-if-action-option() {
    local arg="$1"
    log-debug actions.opt "parsing if-action-option $arg"
    local optdef=${arg/=*/}
    case $arg in
        --*) optdef=${optdef#--};;
        -?)  optdef=${optdef#-} ;;
        ^*)  optdef=$last_parsed_action_id:{optdef#^} ;;
        *)   return;;
    esac
    # format of optdef is [(act_prefix|act[^id]):]optname
    local opt_name act_prefix act_id
    case $optdef in
        *^*:*)
            opt_name=${optdef/*:}
            local act=${optdef/^*/}
            local fullact=${argparse_short_map[$act]:-$act}
            if [[ $act != $fullact ]]; then
                optdef=$fullact^${optdef/*^/}
            fi
            ;;
        *:*)   opt_name=${optdef/*:};;
        *)     opt_name=$optdef;;
    esac
    if ! ${action_option_exists[$opt_name]:-false}; then
        return
    fi
    argparse_parse_count=1
    local value
    if [[ $arg == *=* ]]; then
        value="${arg/*=/}"
    elif ${action_option_is_flag[$opt_name]}; then
        value=true
    else
        value="$2"
        argparse_parse_count=2
    fi
    log-verbose actions.opt "setting action-option $optdef to \"$value\""
    action_option_value[$optdef]="$value"
}


get-action-option-value() {
    local full_option_name=$1
    local key
    local pkg=${module_package[${action_module[$action]}]}
    local prefix; for prefix in $action_id: $action: ${action_short[$action]:-}: ${pkg}: ""; do
        local shorts=${action_option_shorts[$action:$full_option_name]:-}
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
    if ${action_option_is_flag[$full_option_name]}; then
        log-trace actions.opt "no value found for option $action_id:$full_option_name"
        echo false
    else
        log-trace actions.opt "no value found for option $action_id:$full_option_name"
    fi
}
