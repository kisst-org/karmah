
# This function is called before anything else, to immediately make logging work
init-loggers() {
    declare -gA log_level_int_value=(
      [fatal]=0
      [error]=10
      [warn]=20
      [info]=30
      [verbose]=40
      [debug]=50
      [trace]=60
    )
    declare -ga log_level_lookup=()
    declare -g skip_debug=true
    declare -g skip_trace=true
    declare -g skip_verbose=true

    local key; for key in ${!log_level_int_value[@]}; do
        local -i val=${log_level_int_value[$key]}
        log_level_lookup[$val]=$key
    done
    declare -gA logger_config=(
        [level]=info
        [format]="LOG %s\n"
        [format:error]="ERROR %s\n"
        [format:warn]="WARN %s\n"
        [format:info]="# %s\n"
        [format:verbose]="## %s\n"
        [format:verbose.cmd]="    %s\n"
        [format:debug]="### %s\n"
        [format:trace]="#### %s\n"
        [appender]=log-to-console #log-to-console-with-timestamp
    )
}

loggers::init-module() {
    add-module-summary "control what logging is shown"
    add-func-option v  verbose  ""    "give more output"
    add-func-option q  quiet    ""    "show no output"
    help_level=expert
    add-help-item -l --log-level option:--log-level "<logger> <lvl>"  "set a logger level config e.g. --log-level cmd verbose"
    add-help-item -d --debug-log option:--debug-log "<logger>"        "set a logger level to debug"
    add-help-item "" --log option:--log "<cfg> <lvl>"  "set a log config e.g. --log level:cmd verbose"
    add-help-item "" ""   "option:--log-<cfg>" "<lvl>" "set a log config e.g. --log-level:cmd verbose"
    append-argparse-func parse-if-multi-verbose-option
    append-argparse-func parse-if-log
}

increase-log-level() {
    local inc=${1:-10}
    local old_level=${logger_config[level]:-info}
    local -i value=${log_level_int_value[$old_level]}
    value=$(($value + $inc))
    local new_level=${log_level_lookup[$value]:-trace}
    $skip_debug || log-debug logger "increasing log-level from $old_level to $new_level"
    logger_config[level]=$new_level
}

parse-if-multi-verbose-option() {
    case $1 in
        -vv)  increase-log-level 20; argparse_parse_count=1; skip_debug=false;; # skip_debug is left true!
        -vvv) increase-log-level 30; argparse_parse_count=1; skip_trace=false;; # skip_debug and trace are left true!
    esac
}
option::verbose()   { increase-log-level 10;      argparse_parse_count=1; skip_verbose=false; }
option::quiet()     { logger_config[level]=error; argparse_parse_count=1;}

parse-if-log() {
    local arg=$1
    if [[ $arg == --log ]]; then
        local cfg=$2 value=$3
        argparse_parse_count=3
    elif [[ $arg == --log-level ]] || [[ $arg == -l ]]; then
        local cfg=level:$2 value=$3
        argparse_parse_count=3
    elif [[ $arg == --debug-log ]] || [[ $arg == -d ]]; then
        local cfg=level:$2 value=debug
        argparse_parse_count=2
    elif [[ $arg == --log-* ]]; then
        local cfg=${arg#--log-} value=$2
        argparse_parse_count=2
    else
        return 0
    fi
    $skip_debug || log-debug logger "setting log-config $cfg to $value"
    logger_config[$cfg]=$value
}

find-logger-level()  { find-logger-config level $1; }

find-logger-config() {
    local type=$1 logger=$2
    local path=$type
    #stderr-verbose  type=$type logger=$logger path=$path
    local result="${logger_config[$path]}";
    sep=:
    for part in ${logger//./ }; do
        #stderr-verbose type=$type logger=$logger path=$path result=$result
        path="$path$sep$part"
        sep=.
        result="${logger_config[$path]:-$result}"
    done
    echo "$result"
}

logger-shows-level() {
    local logger=$1 level=$2
    local lvl=$(find-logger-level $logger)
    #stderr-verbose logger=$logger lvl=$lvl
    (( ${log_level_int_value[$lvl]} >= ${log_level_int_value[$level]} ))
}

# special functions for the root logger
log-shows-warn()    { (( ${log_level_int_value[${logger_config[level]}]} >= ${log_level_int_value[warn]} )); }
log-shows-info()    { (( ${log_level_int_value[${logger_config[level]}]} >= ${log_level_int_value[info]} )); }
log-shows-verbose() { (( ${log_level_int_value[${logger_config[level]}]} >= ${log_level_int_value[verbose]} )); }
log-shows-debug()   { (( ${log_level_int_value[${logger_config[level]}]} >= ${log_level_int_value[debug]} )); }

##########################
# logging functions

log-to-console() {
    local level=$1 logger=$2 message="$3"
    local format="$(find-logger-config format $level.$logger)"
    printf "$format" "$message" >/dev/stderr
}
log-to-console-with-timestamp() {
    local level=$1 logger=$2 message="$3"
    local format="$(find-logger-config format $level.$logger)"
    printf "%s $format" ":$(date -I)" "$message"
}


log-at-level() {
    local level=$1 logger=$2 message="$3"
    if $(logger-shows-level $logger $level); then
        local appender="$(find-logger-config appender $level.$logger)"
        $appender $level $logger "$message"
    fi
}

log-error()   { log-at-level error $1 "$2"; }
log-warn()    { log-at-level warn $1 "$2"; }
log-info()    { log-at-level info $1 "$2"; }
log-verbose() { log-at-level verbose $1 "$2"; }
log-debug()   { log-at-level debug $1 "$2"; }
log-trace()   { log-at-level trace $1 "$2"; }

ilog-error()     { log-at-level error   init.${module:-core} "init: $1"; }
ilog-warn()      { log-at-level warn    init.${module:-core} "init: $1"; }
ilog-info()      { log-at-level info    init.${module:-core} "init: $1"; }
ilog-verbose()   { log-at-level verbose init.${module:-core} "init: $1"; }
ilog-debug()     { log-at-level debug   init.${module:-core} "init: $1"; }
ilog-trace()     { log-at-level trace   init.${module:-core} "init: $1"; }

mlog-error()     { log-at-level error   ${module:-core} "$1"; }
mlog-warn()      { log-at-level warn    ${module:-core} "$1"; }
mlog-info()      { log-at-level info    ${module:-core} "$1"; }
mlog-verbose()   { log-at-level verbose ${module:-core} "$1"; }
mlog-debug()     { log-at-level debug   ${module:-core} "$1"; }
mlog-trace()     { log-at-level trace   ${module:-core} "$1"; }

function print-stack-trace() {
    local offset=${1:-1}
    for idx in "${!FUNCNAME[@]}"; do
        if [[ $idx -lt $offset ]]; then continue; fi # do not print this function
        local file="${BASH_SOURCE[$idx]}"
        file=${file/*\/bin\//bin/}
        local func="${FUNCNAME[$idx]}"
        local line="${BASH_LINENO[$(( idx - 1 ))]}"
        printf '\tat %s:%s\t%s\n' "${file/*\/lib\//lib/}" "$line" "$func"
    done
}
