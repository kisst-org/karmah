
commands::declare-vars() {
    declare -g command_to_run=""
    declare -g default_command
    declare -gA command_function=()
    declare -gA command_param_count=()
    declare -ga command_param_values=()
}
commands::init-module() {
    append-argparse-func parse-if-command
}

commands-show-help() { list-help-items command; }

parse-if-command() {
    local name=$1
    if [[ -z ${command_function[$name]:-} ]]; then  return 0; fi
    if [[ ! -z ${command_to_run:-} ]]; then
        log-warn command "overriding current command $command_to_run with $name"
    fi
    command_to_run=$name
    declare -i i
    local count=${command_param_count[$name]:-0}
    command_param_values=()
    if [[ $count == @ ]]; then
        argparse_parse_count=${#}
        shift
        $skip_verbose || log-verbose command "adding command $name all params \($*\)"
        command_param_values=("$@")
        return
    fi
    for ((i=1;i<=count;i++)); do
        shift
        $skip_verbose || log-verbose command "adding command $name param \"$1\" "
        command_param_values+=("$1")
    done
    argparse_parse_count=$(( 1+count ))
}

add-command() {
    local short=$1 name=$2 params="$3" summary=${4:-no summary}
    if [[ ! -z $short ]]; then argparse-add-short $short $name; fi
    command_function[$name]=command::$name
    if [[ ! -z $params ]]; then
        # TODO; use param names for count
        command_param_count[$name]=$params
    fi
    add-help-item "$short" $name command:$name "" "$summary"
}

run-active-command() {
    local command=${command_to_run:-$default_command}
    ${command_function[$command]} "${command_param_values[@]}"
}
