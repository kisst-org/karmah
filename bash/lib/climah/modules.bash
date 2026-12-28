
init-module-system() {
    declare -g modules=""
    declare -gA module_package=()
    declare -gA module_loaded=()
    declare -gA module_enabled=()
    declare -gA module_summary=()
    declare -gA module_parent=()
    declare -gA module_children=()
    declare -g all_modules=""
    declare -gA module_help_level=()
    : ${default_module_help_level:=basic}
    module_default_enabled=true
    if [[ -v enable_modules ]]; then
        module_default_enabled=false
        local mod; for mod in ${enable_modules//,/ }; do
            module_enabled[$mod]=true
        done
    elif [[ -v disable_modules ]]; then
        local mod; for mod in ${disable_modules//,/ }; do
            module_enabled[$mod]=false
        done
    fi
    local mod; for mod in ${basic_help_modules:-}; do
        module_help_level[$mod]=basic
    done
}

init-module() {
    local module="$1"
    local package=${module/-*/}
    module_package[$module]=$package

    if ! ${module_enabled[$module]:-$module_default_enabled}; then
        $skip_debug || log-debug modules "skipping module $module because it is disabled"
    elif ! ${module_loaded[$module]:-false}; then
        module_loaded[$module]=true
        all_modules+=" $module"
        help_level=${module_help_level[$module]:-${default_module_help_level:-basic}}
        $skip_debug || log-debug modules "running $module::init-module"
        if ${module_timing:-false}; then 
            TIMEFORMAT="real timing of $module init-module %3R"
            time ${module}::init-module
        else
            ${module}::init-module
        fi
    fi
}
require-modules() {
    local mod
    for mod in "${@}"; do
        module_enabled[$mod]=true
        init-module $mod
    done
}

init-parent-module() {
    local parent=$1
    module_parent[$module]=$parent
    module_children[$parent]+=" $module"
    init-module $parent
}

add-module-help() { add-module-summary "$@"; } # TODO: deprecated
add-module-summary() {
    local summary="${1:-info about module $module}" key
    module_summary[$module]="$summary"
    add-help-item "" $module module:$module "" "$summary"
}

show-related-modules() {
    local module=$1
    if [[ -z ${module_children[$module]:-} && -z ${module_parent[$module]:-} ]];
        then return
    fi
    echo
    echo related modules:
    for m in ${module_parent[$module]:-} ${module_children[$module]:-}; do
        printf "  %-20s %s\n" $m "${module_summary[$m]:-}"
    done
}

show-help-about-module() {
    local key=$1 type=$(help-item-type $1) name=$(help-item-name $1) module=$(help-item-module $1)
    echo module $name: ${help_item_summary[$key]:-no summary}
    show-related-modules $name
    help_show_level=all
    help_show_module=$name
    echo
    show-help-section $module::command
    show-help-section $module::option
    # TODO: make this extensible such that climah knows not about actions or karmah
    show-all-actions-in-module $module
    show-help-section $module::karmah-var
}


show-module-md-text() {
    local mod=$1;
    : ${module_docs_dir:=$(dirname $(readlink -f $climah_prog_path))/docs}
    local func=show-md-help-about-module-$mod
    local file=${module_docs_dir:-docs}/module-$mod.md
    if $(function-exists $func); then
        $func
    elif [[ -f $file ]]; then
        cat $file
    fi
}
show-md-for-help-item() {
    local key=$1 type=$(help-item-type $1) name=$(help-item-name $1) module=$(help-item-module $1)
    show-module-md-text $module | sed -n "/^## $type $name/,/^## /p" | grep -v '^##' || true
}
show-text-for-help-item() { show-md-for-help-item $1 | sed -e '/^```/d'; }



declare-all-module-vars() {
    init-module-system
    #local func # TODO remove
    # first declare any variables that might be used in other modules
    local var_modules=$(set | grep -E '^[A-Za-z-]*::declare-vars'| sed -e 's/::declare-vars.*//')
    var_modules="$(echo $var_modules)"  # change newlines into spaces
    $skip_trace || log-trace modules "found ::init-vars for: $var_modules"
    local mod; for mod in $var_modules; do
        # TODO: if ${module_enabled[$mod]:-$module_default_enabled}; then
        # load all vars, even disabled modules, because required modules are not known yet
        ${mod}::declare-vars
    done
}

init-all-modules() {
    # Then load modules, that may need variable from other modules
    local modules=$(set | grep -E '^[A-Za-z-]*::init-module ()'| sed -e 's/::init-module.*//')
    modules="$(echo $modules)"  # change newlines into spaces
    $skip_trace || log-trace modules "found modules: $modules"
    local mod; for mod in "$@" $modules; do
        if ${module_enabled[$mod]:-$module_default_enabled}; then
            init-module $mod
        fi
    done
}
