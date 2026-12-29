
action-var::declare-vars() {
    # the list of all vars for a specific action
    declare -gA action_vdefs=()
    # key: ref
    declare -gA action_vref_summary=()
    declare -gA action_vref_options=()
    declare -g skip_av_checks=${karmah_skip_av_checks:-false}
}

# adding vardefs to actions
calc-action-vref-from-vdef() { local vdef=${1//=*/}; echo ${vdef//+/};  }


# add-karmah-var short var arg summ
add-karmah-var() { :; } # TODO only needed for migration


add-action-var() {
    local act=$1 vdef="$2" options="${3:-}" summary="${4:-}"
    local vref=$(calc-action-vref-from-vdef $vdef)
    if [[ -z $act || $act == - ]]; then
        act=$last_added_action
    fi
    # add options and summary, if passed as arguments 3 and 4
    check-and-store-action-vref-options $vref "$options"
    check-and-store-action-vref-summary $vref "$summary"
    action_vdefs[$act]+=" $vdef"
}
prepare-action-var() {
    local vdef="$1" options="${2:-}" summary="${3:-}"
    local vref=$(calc-action-vref-from-vdef $vdef)
    store-action-vref-options $vref "$options"
    store-action-vref-summary $vref "$summary"
}
use-action-vars() {
    local act=$1; vdefs=${2:-}
    if [[ -z $act || $act == - ]]; then
        act=$last_added_action
    fi
    if ${skip_av_checks}; then
        # skip all the validation
        ilog-debug "fast-track $act: uses $vdefs"
        action_vdefs[$act]+=" ${vdefs//,/ }"
        return
    fi
    local vdef; for vdef in ${vdefs//,/ }; do
        vdef=${vdef//%c/,} # commas in a vdef default value should be escaped as %c
        vdef=${vdef//%%/%} # percentage in a vdef default value can be escaped as %%
        add-action-var $act "$vdef"
    done
}

store-action-vref-summary() {
    local vref="$1" summary="${2:-}"
    if ! $(check-func-arg-is-not-empty summary "for $vref"); then return; fi
    if [[ ! $skip_av_checks && -v action_vref_summary[$vref] ]]; then
        if [[ "${action_vref_summary[$vref]:-}" == "$summary" ]]; then
            ilog-warn "storing $vref summary twice to \"$summary\""
        else
            ilog-error "not overriding $vref summary with \"$summary\""
        fi
    else
        $skip_debug || log-debug action.var "preparing vref \"$1\" summary: \"${2:-}\""
        action_vref_summary[$vref]="$summary"
    fi
}
store-action-vref-options() {
    local vref="$1" options="${2:-}"
    if ! $(check-func-arg-is-not-empty options "for $vref"); then return; fi
    local name=${vref/*:/}
    options=${options//@n/$name}
    if [[ ! $skip_av_checks && -v action_vref_options[$vref] ]]; then
        if [[ "${action_vref_options[$vref]:-}" == "$options" ]]; then
            ilog-warn "storing $vref options twice to $options"
        else
            ilog-error "not overriding $vref options with $options"
        fi
    else
        action_vref_options[$vref]="${options#%}"
        declare-action-options-for-parser "$options"
    fi
}

check-and-store-action-vref-summary() {
    local vref=$1 summary="${2:-}"
    if [[ -z $summary ]]; then
        if [[ ! -v action_vref_summary[$vref] ]]; then
            log-warn actions.var "unknown summary for $vref"
        fi
    else
        store-action-vref-summary $vref "$summary"
    fi
}

check-and-store-action-vref-options() {
    local vref=$1 options="${2:-}"
    if [[ -z $options ]]; then
        if [[ ! -v action_vref_options[$vref] ]]; then
            log-warn actions.var "unknown options for $vref"
        fi
    else
        store-action-vref-options $vref "$options"
    fi
}

############
# setting vars to values

split-action-vdef-into-vars() {
    local vdef="$1"
    pkg=${vdef/:*/} name=${vdef/*:/}
    case $vdef in
        ++*:*) pkg=${pkg#++}; mandatory=++;;
        +*:*)  pkg=${pkg#+};  mandatory=+;;
        *:*=*) default_value="${name/*=/}"; name=${name/=*/};;
        *:*) : ;; # valid format
        *)
            log-warn actions.var "action-var should be in format pkg:name, will ignore $vdef"
            return;;
    esac
    vref=$pkg:$name
    av_name=av_${pkg//-/_}_$name
}

set-action-var-value() {
    local vdef=$1
    local vref pkg name mandatory default_value av_name
    split-action-vdef-into-vars $vdef
    if [[ ! -v action_vref_summary[$vref] ]]; then
        log-error actions.var "unknown vref $ref for action $action"
        return
    fi
    $skip_debug || log-debug actions.var "looking for action-var $vref"
    local value is_flag=false
    set-value-from-action-param  $action_id  $name
    set-value-from-action-option $action_id  $vref
    set-value-from-possible-vars $action_id  ${pkg} ${name}
    if [[ -v value ]]; then
        $skip_verbose || log-verbose action.var "setting action-var $av_name to \"$value\""
        read $av_name <<<"$value"
    else
        if ${mandatory:-false}; then
            log-warn action.var "mandatory action-var $varname for action $action is empty"
            # exit 1 # TODO, should it be possible to enable this
        else
            if [[ -v default_value ]]; then
                value="${default_value}"
            elif ${is_flag}; then
                $skip_verbose || log-verbose actions.opt "setting flag action-var $av_name to \"false\""
                value=false
            else
                $skip_verbose || log-verbose actions.var "no value provided for action $action_id var $vref"
            fi
        fi
    fi
}

set-value-from-possible-vars() {
    local action=${1//-/_} pkg=${2//-/_} name=$3
    if [[ -v value ]]; then return; fi # already set
    local varnames
    varnames+=" ${action}_$name"
    varnames+=" ${pkg}_$name"
    varnames+=" default_${action}_$name"
    varnames+=" default_${pkg}_$name"
    local vn; for vn in $varnames; do
        if [[ -v $vn ]]; then
            value="${!vn}"
            $skip_debug || log-debug actions.var "found action-var $vn=$value"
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
