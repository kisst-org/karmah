std-action-vars::init-module() {
    add-module-summary "some standard actions and vars"

    prepare-action-varref  std:path     =        "the path to copy or diff"
    prepare-action-varref  std:ttl      =        "set the ttl voor a token, e.g. 30m of 0d"
    prepare-action-varref  std:grep     =,g      "get/grep a pattern/field from the lookp info"
    prepare-action-varref  std:yes      %=,y     "do not wait for confirmation"
    # text, message and prompt are different, to avoid conflicts (especially with -m)
    prepare-action-varref  std:text     =,txt    "the text to be shown"
    prepare-action-varref  std:message  =,msg,m  "a message to be shown"
    prepare-action-varref  std:prompt   =        "the text to be prompted"

    declare-action "" ask    "ask for confirmation \(unless --yes is specified\)"
    use-action-vars  - std:yes,std:message
    add-action-param - :message        "the text to be echoed as optional parameter"

    declare-action e echo "echo an arbitrary message"
    use-action-vars  - std:text
    add-action-param - :text  "the text to be echoed as optional parameter"
}

action::echo() {
    echo $text
    action_already_run[echo]=false # will be asked again if ask is run multiple times
}

action::ask() {
    action_already_run[ask]=false # will be asked again if ask is run multiple times
    if $yes; then
        log-info deploy "ask skipped, because --yes is specified"
        return 0
    fi
    local answer
    read -p ${message:-'do you want to continue [y/N]? '} answer
    if [[ "${answer}" != y ]]; then
        log-info deploy 'Stopping karmah'
        exit 1
    fi
}
