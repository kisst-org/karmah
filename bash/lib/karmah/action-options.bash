
action-option::declare-vars() {
    # for each action
    declare -gA action_options=()
    # for each action:option
    declare -gA action_option_shorts=()
    declare -gA action_option_prefix=()
    declare -gA action_option_summary=()
    # keys                  action:option prefix:option and option
    declare -gA action_option_exists=()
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
    local prefix=$package
    if [[ $opt == *:* ]]; then
        prefix=${opt/:*/}
        opt=${opt/*:/}
    fi
    action_options[$act]+=" $opt"
    action_option_shorts[$act:$opt]="$shorts"
    action_option_summary[$act:$opt]="$summary"
    local o; for o in $opt ${shorts//,/ }; do
        local key; for key in $o $act:$o $prefix:$o; do
            action_option_exists[$key]=true
        done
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
        *^*:*) opt_name=${optdef/*:}; act_prefix=${optdef/^*/}; act_id=${optdef/:*/};;
        *:*)   opt_name=${optdef/*:}; act_prefix=${optdef/:*/};;
        *)     opt_name=$optdef;
    esac
    local key=$opt_name
    if [[ -v act_id ]]; then
        log-debug actions.opt "option $arg is action_id option $key"
        key=${act_id/*^/}
    fi
    if [[ -v act_prefix ]]; then
        # key=${argparse_short_map[$act_prefix]:-$act_prefix}
        log-debug actions.opt "option $arg is action/prefix specific option $key"
    else
        log-debug actions.opt "option $arg is generic option $key"
    fi
    if ! ${action_option_exists[$key]:-false}; then
        return
    fi
    argparse_parse_count=1
    local value
    if [[ $arg == *=* ]]; then
        value="${arg/*=/}"
    else
        value="$2"
        argparse_parse_count=2
    fi
    local valkey=${act_id:-$key}
    log-verbose actions.opt "setting action-option $valkey to \"$value\""
    action_option_value[$valkey]="$value"
}


get-action-option-value() {
    local full_option_name=$1
    local key
    local pkg=${module_package[${action_module[$action]}]}
    local prefix; for prefix in $action_id: $action: ${pkg}: ""; do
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
    log-trace actions.opt "no value found for option $action_id:$full_option_name"
}
