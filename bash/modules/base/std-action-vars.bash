std-action-vars::init-module() {
    add-module-summary "some standard actions and vars"

    prepare-action-var  path     =        "the path to copy or diff"
    prepare-action-var  ttl      =        "set the ttl voor a token, e.g. 30m of 0d"
    prepare-action-var  grep     =,g      "get/grep a pattern/field from the lookp info"
    prepare-action-var  yes      %=,y     "do not wait for confirmation"
    prepare-action-var  message  =,msg,m  "the text to be echoed as option or var"

    declare-action "" ask    "ask for confirmation \(unless --yes is specified\)"
    use-action-vars - std:yes

    declare-action e echo "echo an arbitrary message"
    use-action-vars  - std:message
    add-action-param - :message        "the text to be echoed as optional parameter"
}

action::ask() {
    if $yes; then
        log-info deploy "ask skipped, because --yes is specified"
        return 0
    fi
    local answer
    read -p 'do you want to continue [y/N]? ' answer
    if [[ "${answer}" != y ]]; then
        log-info deploy 'Stopping karmah'
        exit 1
    fi
    action_already_run[ask]=false # will be asked again if ask is run multiple times
}
