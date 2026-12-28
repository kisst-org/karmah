# karmah: do stuff based on *.karmah file
karmah-main() {
    declare -g karmah_var_list=""
    # too many actions and options so only show some basic stuff
    default_module_help_level=expert
    basic_help_modules="loggers actions options commands"
    climah-init "$@"
    climah_prog=karmah
    append-argparse-func parse-if-target
    climah-parse-args "$@"
    climah-run
}


karmah::declare-vars() {
    declare -g local_vars=""
    declare -gA action_already_run=() # this shouldnt be global but strange bug with printing
}

karmah::init-module() {
    add-module-summary "mechanism to set vars per target to be used by actions"
    add-command "" version ""  "show version of karmah"
    help_level=expert
    add-command run run-karmah-actions "" "run one or more actions for all targets (default command)"
    climah_prog=karmah
    default_command=run-karmah-actions
    default_action=render
    # prepare-action-var-todo karmah_klass   =  "defines extra vars and methods"
    # prepare-action-var-todo disable_target =  "flag to signal that the target should be skipped"
    add-value-option "" only-if     func "run target only if a function returns true"
    add-value-option "" skip-if     func "skip target if a function returns true"
    add-help-topic karvar karmah-var "show all karmah-vars"
}

command::version() { echo karmah version: $karmah_version; }
command::run-karmah-actions() { run-func-for-targets run-karmah-actions; }
run-karmah-actions() {
    # declare -A action_already_run=() # 2>&1 >/dev/null  # TODO: why is this printed?????
    action_already_run=()
    if [[ -e $target_path ]]; then
        $skip_trace || log-trace karmah.var "clearing karmah-vars $karmah_var_list $local_vars"
        local $karmah_var_list $local_vars # TODO remove local vars
        load-main-karmah-file
        local current_klass=${karmah_klass}
        $skip_verbose || log-verbose karmah "calling ${karmah_klass}::init-karmah"
        ${karmah_klass}::init-karmah
        local func=$(get-option-value skip-if)
        if [[ ! -z $func ]]; then
            if $($func); then
                log-info karmah "skipping $target_path because $func returned true"
                return
            fi
        fi
        local onlyfunc=$(get-option-value only-if)
        if [[ ! -z $onlyfunc ]]; then
            if ! $($onlyfunc); then
                log-info karmah "skipping $target_path because $onlyfunc returned false"
                return
            fi
        fi
        run-actions "$action_list"
    else
        log-info karmah "skipping non existing path $target_path"
    fi
}

init-parent-karmah() {
    local parent=$1
    $skip_verbose || log-verbose karmah "init karmah of parent klass ${parent}"
    if $(function-exists $parent::init-klass); then
        current_klass=$parent $parent::init-klass
    else
        declare-parent-klass $parent
        current_klass=$parent $parent::init-karmah # for backward compatibility
    fi
}

base::init-karmah() { $skip_verbose || log-verbose karmah "using base karmah_klass initializer"; }

load-main-karmah-file() {
    if [[ -f $target_path ]]; then
        karmah_file=$target_path
        karmah_dir=$(dirname $karmah_path)
    elif [[ -d ${target_path:-} ]]; then
        karmah_dir=$target_path
        karmah_file=($target_path/*.karmah) # use array for globbing
    fi
    karmah_parent_dir=$(dirname $karmah_dir)
    if [[ ! -f ${karmah_file:-} ]]; then
        log-info karmah "skipping $target_path"
        # TODO: warn, error or skip
        return 0
    fi
    load-karmah-file
    if ${disable_target:-false}; then
        abort_actions=true
        log-info actions "skipping $target_path, because disable_target is set to true"
        return
    fi
}

load-karmah-file() {
    declare -g karmah_klass
    if [[ ! -f "${karmah_file}" ]]; then
        log-info karmah "skipping non-existing karmah-file $karmah_file"
        return
    fi

    karmah_dir=$(dirname $karmah_file)
    use-paths ${karmah_dir}
    $skip_verbose || log-verbose karmah "loading $karmah_file"
    source ${karmah_file}
}

load-optional-karmah-file() {
    local karmah_file=$1
    if [[ -f $karmah_file ]]; then
        $skip_verbose || log-verbose karmah "loading karmah-file $karmah_file"
        source $karmah_file
        use-paths $karmah_file
    else
        $skip_verbose || log-verbose karmah "skipping non-existing karmah-file $karmah_file"
    fi
}
