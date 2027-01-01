
helm::init-module() {
    require-modules kube  # for prepared vars
    add-module-summary "actions to work with helm"
    local skip_av_checks=${karmah_skip_av_checks:-true} # speedup, unless explicitely set

    prepare-action-var helm:json_path      @n,path,p   "the path to show from helm values "
    prepare-action-var helm:value_files    @n,   "a list of the helm values files"
    prepare-action-var helm:chart          @n,   "the helm chart to use"
    prepare-action-var helm:chart_version  @n,   "the version of the helm chart"
    prepare-action-var helm:atomic_wait    @n,   "deprecated"
    prepare-action-var helm:release        @n,   "the helm release name"
    prepare-action-var helm:wait_timeout   @n,   "the timeout waiting for a helm upgrade or install"
    prepare-action-var helm:post_renderer  @n,   "a helm post renderer to be run"

    local use_action_vars=++kube:cluster,++kube:namespace,++helm:chart,++helm:release,helm:value_files,manifest:basedir,manifest:subdir
    declare-action hr helm-render         "run helm template"
    declare-action hd helm-diff           "run diff for target vs helm deployed manifests"
    declare-action HU helm-upgrade        "run helm upgrade --install for target"
    help_level=expert
    declare-action hpv helm-print-value  "print the value of a path in  helm values"
    declare-action HI helm-install        "deprecated: run helm upgrade --install for target"
    declare-action "" helm-uninstall      "run helm uninstall for target"
    declare-action "" helm-pull           "pull a helm chart from a remote repo to helm/charts"
    local use_action_vars=++kube:cluster,++kube:namespace,++helm:chart,++helm:release
    declare-action "" helm-get-manifests  "download helm manifests from cluster"
    declare-action "" helm-import         "annotate the resources as if they are managed by helm"
    declare-action hgv helm-get-values     "show the values used in current release"
    declare-action hcv helm-chart-version-message "add the version of the (local) chart to the git-message"
    # add-flag-option "" force-pull "force pulling a helm chart if already exists" # TODO:
    # add-flag-option "" bg "run helm-update in the background"
    local use_action_vars=++kube:cluster,++kube:namespace
    declare-action hl  helm-ls             "list the helm releases in a namespace"

    use-action-vars helm-render        manifest:basedir,manifest:subdir
    use-action-vars helm-get-manifests manifest:basedir,manifest:subdir
    add-action-param helm-render       :basedir "the basedir to render to"
}

calc-helm-get-manifests-dir()  { calc-kube-manifest-dir "${av_manifest_basedir:-tmp/helm-get}"; }
calc-helm-render-dir()         { calc-kube-manifest-dir "${av_manifest_basedir:-tmp/helm-render}"; }


add-optional-helm-values-file() {
    local f=$1
    if [[ -f $f ]]; then
        log-debug helm "adding values file $f"
        helm_value_files+=" $f"
    else
        log-debug helm "skipping values file $f"
    fi
}

calc-helm-chart-options() {
    if [[ -z ${av_helm_chart_version:-} ]]; then
        echo $av_helm_chart
    else
        echo "$av_helm_chart --version $av_helm_chart_version"
    fi
}

run-helm-simple() {
    local subcmd=$1 args=${@:2}
    local opts="$(helm-cluster-options)"
    run-verbose-cmd helm $subcmd $opts $args
}

action::helm-render() {
    local to_dir="$(calc-helm-render-dir)"
    log-info render "render with helm template to ${to_dir}"
    run-verbose-cmd rm -rf ${to_dir}
    run-verbose-cmd mkdir -p ${to_dir}
    change-paths $to_dir
    run-helm template \| split-yaml-docs-into-files $to_dir
}
render-helm() {
    use-paths ${helm_value_files}
    run-helm template \| split-yaml-docs-into-files $manifest_dir
}


run-helm() {
    local subcmd=$1 args=${@:2}
    local opts="$(helm-cluster-options)"
    opts+=" $av_helm_release"
    opts+=" $(calc-helm-chart-options)"
    if [[ ! -z ${post_renderer:-} ]]; then
        opts+=" --post-renderer ${post_renderer}"
    fi
    local f; for f in ${av_helm_value_files}; do
        opts+=" -f ${f}";
    done
    run-verbose-cmd helm $subcmd $opts $args
}

action::helm-pull() {
    local force_pull=$(get-option-value force-pull false)
    local dir=helm/charts/$chart_name-$av_helm_chart_version
    log-info helm "helm-pull for $chart_name $av_helm_chart_version to $dir"
    if [[ -d $dir ]]; then
        if ${force_pull}; then
            log-verbose helm "$dir already exists, removing it"
            run-verbose-cmd rm -rf $dir
        else
            log-verbose helm "$dir already exists, skipping helm-pull (use --force-pull to override)"
            return 0
        fi
    fi
    local tarfile=tmp/helm-charts/$chart_name-$chart_version.tgz
    if [[ -f $tarfile && ${force_pull} == false ]]; then
        log-verbose helm "$tarfile already exists, skipping helm-pull (use --force-pull to override)"
    else
        run-verbose-cmd mkdir -p $(dirname $tarfile)
        local cmd="helm pull --repo ${chart_repo} ${chart_name} --version ${chart_version} --destination $(dirname $tarfile)"
        run-verbose-cmd ${cmd}
    fi
    run-verbose-cmd mkdir -p $dir
    run-verbose-cmd tar xfz $tarfile --dir $dir --strip-components 1
}

action::helm-upgrade() {
    # always is needed, if previously rendered, diffed to other manifest_dir
    run-pre-actions update,always:render,always:helm-diff,always:ask
    local bg=$(get-option-value bg false)
    log-info helm "helm-upgrade release $av_helm_release"
    : ${atomic_wait:=--wait --rollback-on-failure --timeout ${wait_timeout:-4m}}
    if $bg; then
        climah_wait_for_jobs="fg %%"
        log-info helm "Putting helm upgrade in background job, so commands like kube-log or kube-watch kan run"
        run-helm upgrade --install ${atomic_wait} &
    else
        run-helm upgrade --install --create-namespace ${atomic_wait}
    fi
    local manifest_dir="${deploy_dir:-deployed/manifests}"
    log-info helm "re-rendering to $manifest_dir"
    run-action always:helm-render
}

action::helm-install() {
    run-pre-actions helm-diff,ask
    log-info helm "helm-install for $target_name"
    run-helm install --create-namespace
}

action::helm-uninstall() {
    run-pre-actions ask # helm-diff-delete,ask
    log-info helm "helm-uninstall for $target_name"
    : ${atomic_wait:=--wait --rollback-on-failure --timeout ${wait_timeout:-4m}}
    local default_cmd="helm uninstall"
    run-helm uninstall ${atomic_wait}
}

action::helm-get-manifests() {
    local to_dir="$(calc-helm-get-manifests-dir)"
    local release=${av_helm_release:=$(basename $target_name)}
    log-info helm "helm-get-manifests from helm release ${av_helm_release} in namespace $av_kube_namespace to ${to_dir}"
    run-verbose-cmd rm -rf ${to_dir}
    run-verbose-cmd mkdir -p ${to_dir}
    run-verbose-cmd helm get manifest $av_helm_release $(helm-cluster-options) \| split-yaml-docs-into-files $to_dir
}

action::helm-ls()       { run-helm-simple ls; }
action::helm-history()  { run-helm-simple history $av_helm_release; }
action::helm-get-values() { run-helm-simple get values $av_helm_release $argparse_remaining_args; }
action::helm-diff() {
    run-pre-actions helm-render
    # do a check status to see if the release exists
    local release=${av_helm_release:=$(basename $target_name)}
    log-debug helm "checking for helm release ${av_helm_release} in namespace $av_kube_namespace"
    ignore_cmd_exit_code=true
    run-verbose-cmd helm status $av_helm_release $(helm-cluster-options) >/dev/null
    if [[ ${cmd_exit_code:-0} != 0 ]] ; then
        log-info helm "helm release $av_helm_release does not yet exist in namespace $av_kube_namespace, skipping helm-diff"
        return 0;
    fi

    run-pre-actions helm-get-manifests
    # TODO: the steps below do not work when there is an action override, e.g. helm_get_manifests_basedir=tmp/weird/path
    # because this override only works in the subaction, not in the helm-diff action
    # maybe something like
    #   helm_diff_get_manifests_basedir=tmp/weird/path
    local render_dir="$(calc-helm-render-dir)"
    local get_dir="$(calc-helm-get-manifests-dir)"
    log-info helm "diff ${get_dir} with rendered ${render_dir}"
    # The sed script is to make missing or added manifests stand out more clearly
    run-verbose-cmd diff -r $get_dir $render_dir | sed 's/^Only in /<> ONLY IN /' || true
}

action::helm-print-value() {
    helm-get-path-value $json_path
}

action::helm-import() {
    log-info helm "helm-import for $target_name"
    # based on https://github.com/jzbruno/helm-import/blob/main/helm-import.sh
    run-helm template \| run-kubectl annotate -f- "meta.helm.sh/release-name=${av_helm_release}" "meta.helm.sh/release-namespace=${namespace}" --overwrite || true
    run-helm template \| run-kubectl label -f- "app.kubernetes.io/managed-by=Helm" --overwrite || true
}

# this function will iterate over all helm_value_files
# and get the latest of a certain path
helm-get-path-value() {
    local path=$1
    local f result=""
    if [[ -f ${av_helm_chart}/values.yaml ]]; then
        # TODO: this only works for local charts
        local chart_values_file=${av_helm_chart}/values.yaml
    fi
    for f in ${chart_values_file:-} ${av_helm_value_files}; do
        local val=$(yq $path $f)
        if [[ $val != null ]]; then result=$val; fi
    done
    echo $result
}

helm-update-value-path() {
    local path="$1" value="$2"
    local val_file # find last value file
    local f; for f in $helm_value_files; do
        val_file=$f
    done
    log-verbose helm "updating $path to \"$value\""
    run-verbose-cmd yq -i $path=\"$value\"   $val_file
    change-paths $val_file
}

helm-cluster-options() {
    local cluster=${1:-$av_kube_cluster}
    local context="$(kall-method kube-cluster-context $cluster)"
    local cfg="$(kall-method kube-cluster-config $cluster)"
    local opt=""
    if [[ $cfg != default ]]; then
        opt="--kubeconfig $cfg " # extra space at end
    fi
    opt+="--kube-context ${context} -n $av_kube_namespace"
    echo $opt
}

action::helm-chart-version-message() {
    local version=$(grep ^version: $av_helm_chart/Chart.yaml)
    log-verbose helm "adding to git-message \"$av_helm_chart $version\""
    git-add-message "$av_helm_chart $version"
}
