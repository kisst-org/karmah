
action-option::declare-vars() {
    # key: optname, e.g. replicas repl or R
    declare -gA action_option_exists=()
    declare -gA action_option_is_flag=()
    # keys: action_id:option action:option pkg:option and option
    declare -gA action_option_value=()
}

action-option::init-module() {
    require-modules actions
    append-argparse-func parse-if-action-option
}

declare-action-options-for-parser() {
    local options="$1"
    if [[ $options == %* ]]; then
        options=${options#%}
        local o; for o in ${options//,/ }; do
            action_option_is_flag[$o]=true
        done
    fi
    local o; for o in ${options//,/ }; do
        action_option_exists[$o]=true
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
    elif ${action_option_is_flag[$opt_name]:-false}; then
        value=true
    else
        value="$2"
        argparse_parse_count=2
    fi
    log-verbose actions.opt "setting action-option $optdef to \"$value\""
    action_option_value[$optdef]="$value"
}


# get-action-option-value actid ref
# - actid as set automatically in an action function
# - ref is @act:name or pkg:name
# - when @act, then pkg is the package of the module of action @act
get-action-option-value() {
    local actid=$1 ref=$2
    local value
    set-value-to-action-option $actid $ref
    if [[ -v value ]]; then
        echo $value
    fi
}

# set-value-to-action-option-value actid ref
# - actid as set automatically in an action function
# - ref is @act:name or pkg:name
# - when @act, then pkg is the package of the module of action @act
# sets the var named "value"
set-value-from-action-option() {
    local actid=$1 vref="$2"
    if [[ -v value ]]; then return; fi
    if [[ -z $vref ]]; then return; fi
    local act=${actid/^*/}
    local pkg=${vref//:*/}
    local options=${action_vref_options[$vref]}
    local prefix; for prefix in $actid: $act: ${action_short[$act]:-}: ${pkg}: ""; do
        local opt; for opt in ${options//,/ }; do
            local key=$prefix$opt
            : ${full_option_name:=$opt}
            # log-trace actions.opt "checking $key for $action_id:$full_option_name"
            if [[ -v action_option_value[$key] ]]; then
                value="${action_option_value[$key]}"
                log-debug actions.opt "found option value for $action_id:$full_option_name, $key=$value"
                return
            fi
        done
    done
    if ${action_option_is_flag[$full_option_name]:-false}; then
        log-debug actions.opt "use false for flag option $action_id:$full_option_name"
        value=false
    else
        log-trace actions.opt "no value found for option $action_id:$full_option_name"
    fi
}

get-optref-pkg() {
    local ref=$1
    local pkg=${ref/:*}
    if [[ $ref == @*:* ]]; then
        local act=${pkg#@}
        if [[ -v action_module[$act] ]]; then
            local mod=${action_module[$act]}
            echo ${module_package[$mod]:-none}
        else
            log-warn action.opt "unknown action $act in get-value for opt-ref $ref"
        fi
    elif [[ $ref == *:* ]]; then
        echo $pkg
    else
        log-warn action.opt "invalid option-ref format $ref, should be <pkg>:id"
    fi
}
