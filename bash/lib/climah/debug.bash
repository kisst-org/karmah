
debug::init-module() {
    add-module-summary "some useful stuff when debugging"
    append-argparse-func parse-if-debug-option
    help_level=expert
    add-command dpv debug-print-vars    1 "print a var"
    add-command dpa debug-print-arr     1 "print an array in readable format"
    add-command dcf debug-call-function @ "call a function with all remaining parameters"
}

dbg() { echo DEBUG >/dev/stderr $@; }
dbg-map() { declare -p $1 | sed 's/\[/\n\[/g' |sort; }

command::debug-print-vars() {
    local var; for var in "$@"; do
        if [[ -v $var ]]; then
            declare -p $var
        else
            declare -p $var | sed 's/\[/\n\[/g'
        fi
    done
}
command::debug-print-arr() { dbg-map $1; }
command::debug-call-function() { "$@"; }

parse-pre-init-debug() {
    declare -g debug_init_phase=true
    for arg in "$@"; do
        parse-if-debug-option $arg
    done
    $skip_debug || log-debug logger "root log-level ${logger_config[level]:-unknown}"
    unset debug_init_phase
}

_set-init-debug-level() {
    argparse_parse_count=1
    # ignore if not in init phase
    if ${debug_init_phase:-false}; then
        logger_config[level]=$1;
        log-info debug "setting log level for init-phase to ${logger_config[level]}"
    fi
}

parse-if-debug-option() {
    case $1 in
        --debug-init-verbose) _set-init-debug-level verbose; skip_verbose=false;;
        --debug-init-debug)   _set-init-debug-level debug; skip_debug=false;;
        --debug-init-trace)   _set-init-debug-level trace; skip_trace=false;;
    esac
}
