
deploy::init-module() {
    add-module-summary "actions to work with deploy/plan"
    declare-action  D deploy "render to deployed/manifests and optionally deploy to kubernetes"
    add-func-option y yes "" "do not ask for confirmation (with ask, deploy, ...)"
    help_level=expert
    declare-action p  plan   "show what deploy action would do"
    declare-action "" ask    "ask for confirmation (unless --yes is specified)"
    prepare-action-var "" prompt msg "specify a prompt"
    prepare-action-vars-for-actions prompt:="want-TO-continue" ask
    add-action-var p prompt msg "prompt to show"
    yes_arg=""
}

option::yes() { yes_arg="--yes"; }

action::ask() {
    if [[  $yes_arg == --yes ]]; then
        log-info deploy "ask skipped, because --yes is specified"
        return 0
    fi
    local answer
    # read -p "do you want to continue [y/N]? " answer
    echo PROMPT=${prompt:-no prompt}; answer=y # XXX
    if [[ "${answer}" != y ]] ;then
        log-info deploy "Stopping karmah"
        exit 1
    fi
    action_already_run[ask]=false # will be asked again if ask is run multiple times
}

action::deploy() {
    local deploy_actions=$(add-commas ${deploy_actions:-render,git-diff,ask,git-commit})
    git-add-message "deploy $target_name"
    log-info deploy "deploying $target_name with actions ${deploy_actions// /,}"
    run-actions $deploy_actions # This is depends on karmah_klass
}

action::plan() {
    local actions=$(add-commas ${plan_actions:-render,git-diff})
    log-info deploy "planning deploy $target_name with actions: ${actions// /,}"
    run-actions $actions
}

action::undeploy() {
    local actions=$(add-commas ${undeploy_actions:-render-rm,git-diff,ask,git-commit})
    log-info deploy "undeploying ${target_name} with actions: ${actions}"
    run-actions $actions
}
