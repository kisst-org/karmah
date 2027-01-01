
deploy::init-module() {
    add-module-summary "actions to work with deploy/plan"
    declare-action D  deploy "render to deployed/manifests and optionally deploy to kubernetes"
    declare-action p  plan   "show what deploy action would do"
}

action::deploy() {
    local deploy_actions=$(add-commas ${deploy_actions:-render,git-diff,ask,git-commit})
    git-add-message "deploy $target_name"
    log-info deploy "deploying $target_name with actions ${deploy_actions// /,}"
    run-sub-actions $deploy_actions # This is depends on karmah_klass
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
