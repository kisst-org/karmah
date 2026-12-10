
log-cmd::init-module() {
    add-module-summary "control logging and execution of commands"
    add-func-option S show-script "" "show script of commands that would be executed"
    add-flag-option D dry-run        "do not execute the actual commands"
    add-flag-option C check          "check-mode only run commands that will not change anything"
}

option::show-script() {
    logger_config[level:cmd]=verbose
    set-option-value dry-run true
    option::yes
}

run-info-cmd()    { run-log-cmd info    "$@"; }
run-verbose-cmd() { run-log-cmd verbose "$@"; }
run-debug-cmd()   { run-log-cmd debug   "$@"; }
run-trace-cmd()   { run-log-cmd trace   "$@"; }
run-log-cmd() {
    local level=$1 maincmd=$2; shift; local cmd="$@"
    local logger=${use_logger:-cmd.$maincmd}
    if [[ ! -z ${module:-} ]]; then
        logger+=".${module}"
    fi
    local do_run=true
    local prefix=""
    if $(get-option-value dry-run false); then
        do_run=false
    elif $(get-option-value check false); then
        if ${run_in_check_mode:-false}; then
            run_in_check_mode=false # reset so every call needs to set explicitely
            do_run=true
        else
            prefix="# "  # prefix to show it is not really run
            do_run=false
        fi
    fi
    if $(logger-shows-level $logger $level); then
        local logmsg="$(printf  '"%s" '  "$@" | sed 's/"\([^ ]*\)"/\1/g')"
        log-at-level $level $logger "$prefix${logmsg//\\|/|}"
    fi
    cmd_exit_code=0
    if ${do_run}; then
        pipe=${cmd/*|/}
        cmd=${cmd/|*/}
        if ${ignore_cmd_exit_code:-false}; then
            $cmd || cmd_exit_code=$?
            ignore_cmd_exit_code=false
        elif [[ "$pipe" == "$cmd" ]]; then
            "$@"
        else
            # TODO: if cmd/pipe had arguments with spaces, this will not work
            $cmd | $pipe
        fi
    fi
}
