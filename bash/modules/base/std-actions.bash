std-actions::init-module() {
    add-module-summary "some standard actions and vars"

    prepare-action-var  std:path     @n        "the path to copy or diff"
    prepare-action-var  std:ttl      @n        "set the ttl voor a token, e.g. 30m of 0d"
    prepare-action-var  std:grep     @n,g      "get/grep a pattern/field from the lookp info"
    prepare-action-var  std:yes      %@n,y     "do not wait for confirmation"
    # text, message and prompt are different, to avoid conflicts (especially with -m)
    prepare-action-var  std:text     @n,txt    "the text to be shown"
    prepare-action-var  std:message  @n,msg,m  "a message to be shown"
    prepare-action-var  std:prompt   @n        "the text to be prompted"

    declare-action "" ask    "ask for confirmation \(unless --yes is specified\)"
    use-action-vars  - std:yes,std:message
    add-action-param - :message        "the text to be echoed as optional parameter"

    declare-action e echo "echo an arbitrary message"
    use-action-vars  - std:text
    add-action-param - :text  "the text to be echoed as optional parameter"
}

action::echo() {
    echo $av_std_text
    action_already_run[echo]=false # will be asked again if ask is run multiple times
}

action::ask() {
    action_already_run[ask]=false # will be asked again if ask is run multiple times
    if ${av_std_yes:-false}; then
        log-info deploy "ask skipped, because --yes is specified"
        return 0
    fi
    local answer
    read -p "${av_std_message:-'do you want to continue [y/N]? '} " answer
    if [[ "${answer}" != y ]]; then
        log-info deploy 'Stopping karmah'
        exit 1
    fi
}
