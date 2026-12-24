
update::init-module() {
    add-module-summary "actions to update source files for rendering e.g. (helm values)"
    declare-action u update  "update source files with expressions from --update or --version"
    add-action-var  - update:version @n,V  "specify version (image tag) to use for update"
    use-action-vars - kube:replicas

    help_level=expert
    add-func-option u update expr  "apply a custom update"

    declare -ga updates=()
    argparse_aliases[tmp-start]="kube-tmp-scale --replicas default"
    argparse_aliases[stop]="deploy --replicas 0"
    argparse_aliases[tmp-stop]="kube-tmp-scale --replicas 0"
    argparse_aliases[start]="deploy --replicas default"
}

option::update()   { updates+=("$2"); argparse_parse_count=2; }

action::update() {
    local any_updates=false
    if [[ ! -z ${av_update_version:-} ]]; then
        log-info update "update version to $av_update_version"
        kall-method update-target-version ${av_update_version}
        any_updates=true
        git-add-message "version ${av_update_version}"
    fi
    if [[ ! -z ${replicas:-} ]]; then
        log-info update "update replicas to $replicas"
        kall-method update-target-replicas $replicas
        any_updates=true
        git-add-message "replicas ${replicas}"
    fi
    local u
    for u in "${updates[@]}"; do
        log-info update "custom update function $custom_update_function"
        kall-method update-target "$u"
        git-add-message "update ${u}"
    done
    $any_updates || log-verbose update "no updates specified"
}
