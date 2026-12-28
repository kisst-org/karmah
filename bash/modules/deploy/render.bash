
render::init-module() {
    add-module-summary "actions to render manifests"
    prepare-action-var renderer     = "tool used to render (e.g. helm, kustomize or ytt)"
    prepare-action-var manifest:basedir  @n,to  "base directory where manifests are rendered"
    prepare-action-var manifest:subdir   @n     "path after base directory where manifests are rendered"

    declare-action r render "render manifests to --to <path> (default tmp/manifests)"

    help_level=expert
    declare-action "" compare   "render manifests to --to <path> (default tmp/manifests) and then compare with --with path (default deployed/manifests)"
    declare-action rm render-rm "remove all rendered manifests"
    add-flag-option T  tmp         "render to tmp/manifests (already default), do not commit"

}


action::render() {
    run-pre-actions update
    for r in ${renderer//,/ }; do
        run-actions $renderer-render
    done
}

action::render-rm() {
    log-info render "removing  ${target_name} manifests in ${manifest_dir}"
    run-verbose-cmd rm -rf ${manifest_dir}
}


action::compare() {
    olddir=${manifest_dir}
    local newdir=${with_dir:-deployed/manifests}/${target_name}
    log-info render "comparing ${target_name}: ${manifest_dir} with ${newdir}"
    run-verbose-cmd diff -r $newdir $olddir || true
}

sort-env-vars() {
    if [[ $(yq '.spec.template.spec.containers[].env // null' $1) != null ]]; then
        log-debug render "sorting containers env keys in manifest $1"
        yq -i '.spec.template.spec.containers[].env |= sort_by(.name)' $1
    fi
}

render-copy-files() {
    files_list="$karmah_dir"/files/*.yaml
    run-verbose-cmd cp -f ${files_list} ${manifest_dir}
}
