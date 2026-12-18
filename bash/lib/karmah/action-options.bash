
action-option::declare-vars() {
    # keys action
    declare -gA action_optrefs=()
    # keys optref
    declare -gA action_optref_options=()
    declare -gA action_optref_summary=()
    # keys options
    declare -gA action_option_exists=()
    declare -gA action_option_is_flag=()
    # keys action_id:option action:option pkg:option and option
    declare -gA action_option_value=()
}

action-option::init-module() {
    require-modules actions
    append-argparse-func parse-if-action-option
}

# declare-action-option ref options summ
# - ref is @act:name or pkg:name
#   - when @act  of the module of action @act
#   - pkg=${action_package[${act#@}]}
# - else
#   - pkg=${ref/:*/}
# - moet niet al bestaan?
declare-action-option() {
    local ref=$1 options="$2" summary="$3"
    local pkg=${ref/:*}
    if [[ $ref == @*:* ]]; then
        local act=${pkg#@}
        local mod=${action_module[$act]
        pkg=${module_package[$mod]}
    elif [[ $ref != *:* ]]; then
        log-warn action.opt "invalid option-ref format $ref, should be <pkg>:id"
    fi
    if [[ -v action_optref_options[$ref] ]]; then
        log-warn "optref $ref already exists"
    fi
    if [[ $options == %* ]]; then
        options=${option#%}
        local o; for o in ${options//,/ }; do
            action_option_is_flag[$o]=true
        done
    fi
    local o; for o in ${options//,/ }; do
        action_option_exists=()
    done
    action_optref_options[$ref]="$options"
    action_optref_summary[$ref]="$summary"
}

use-action-option() {
    local act=$1 ref=$2
    if [[ $act == - ]]; then
        act=$last_added_action
    fi
    local is_flag=false
    action_optrefs[$act]+=" $ref"
}

add-action-option() {
    local act=$1 options="$2" summary="$3"
    # TODO: should you also be able to use the short?
    if [[ $act == - ]]; then
        act=$last_added_action
    fi
    local opt1=$(get-first-item-in-list ${options//,/ })
    local ref=@$act:$opt1
    declare-action-option $ref "$options" "$summary"
    use-action-option $act $ref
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
set-value-to-action-option() {}
    local actid=$1 ref=$1
    local act=${actid/^*/}
    local pkg=${get-optref-package $ref}
    local key
    local options=${action_optref_options[$ref]}
    local prefix; for prefix in $actid: $act: ${action_short[$act]:-}: ${pkg}: ""; do
        local opt; for opt in ${options}; do
            key=$prefix$opt
            # log-trace actions.opt "checking $key for $action_id:$full_option_name"
            if [[ -v action_option_value[$key] ]]; then
                log-debug actions.opt "found option value $key for $action_id:$full_option_name"
                # the var "value" should be defined in the calling function
                # this is passed as result, and can be checked with [[ -v value ]]
                value="${action_option_value[$key]}"
                return
            fi
        done
    done
    if ${action_option_is_flag[$full_option_name]}; then
        log-trace actions.opt "no value found for option $action_id:$full_option_name"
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
