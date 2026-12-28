kube-res::init-module() {
    init-parent-module kube
    add-module-summary "actions for generic resources"
    local skip_av_checks=${karmah_skip_av_checks:-true} # speedup, unless explicitely set

    local use_action_vars=++kube:cluster,++kube:namespace,kube:resource
    declare-action KED  kube-edit          "edit a resource"
    declare-action kg   kube-get           "get a resource"
    declare-action kgy  kube-get-yaml      "get a resource in yaml output"
    declare-action kds  kube-describe      "describe a resource"
    declare-action kev  kube-events        "show the events of a resource"
    declare-action kgm  kube-get-manifests
    declare-action kbak kube-backup
}

action::kube-edit()       { run-kubectl edit     $(calc-kube-resource any); }
action::kube-get()        { run-kubectl get      $(calc-kube-resource any); }
action::kube-get-yaml()   { run-kubectl get      $(calc-kube-resource any) -o yaml; }
action::kube-describe()   { run-kubectl describe $(calc-kube-resource any); }
action::kube-events()     { run-kubectl events   $(calc-kube-resource any); }

action::kube-get-manifests() {
    action-summary "get current manifests from cluster to --to <path> (default) deployed/manifests"
    log-info kube "kube get manifests  ${target_name} to ${manifest_dir}"
    run-verbose-cmd rm -rf ${manifest_dir}
    run-verbose-cmd mkdir -p ${manifest_dir}
    run-verbose-cmd kubectl $(kubectl-options) get deploy,svc,sts,cm,ingress -o yaml \| split-yaml-items-into-files $manifest_dir
    ignore_files=configmap_kube-root-ca.crt.yaml
    ignore_files+=" deployment_ingress-nginx-controller.yaml"
    ignore_files+=" service_ingress-nginx-controller-admission.yaml"
    ignore_files+=" service_ingress-nginx-controller.yaml"
    for f in ${ignore_files}; do
        rm -f "${manifest_dir}/$f"
    done
    for f in "${manifest_dir}"/*.yaml; do
         yq -i 'del(.metadata.annotations.["kubectl.kubernetes.io/last-applied-configuration"])' "${f}"
         yq -i 'del(.metadata.uid)' "${f}"
         yq -i 'del(.metadata.resourceVersion)' "${f}"
         yq -i 'del(.metadata.creationTimestamp)' "${f}"
    done
}

action::kube-backup() {
    action-summary "backup specified resources"
    local manifest_dir="$(get-option-value to "tmp/backup-$(date -Idate)/$av_kube_cluster")"
    local res; for res in ${kube_resource//,/ }; do
        log-info kube.backup "backing up $res to $manifest_dir"
        run-kubectl get $res "${@}" -o yaml| split-yaml-items-into-files $manifest_dir
    done
    for f in "${manifest_dir}"/*.yaml; do
        log-info kube.backup "cleaning up $f"
        yq -i 'del(.metadata.annotations.["kubectl.kubernetes.io/last-applied-configuration"])' "${f}"
        yq -i 'del(.metadata.uid)' "${f}"
        yq -i 'del(.metadata.resourceVersion)' "${f}"
        yq -i 'del(.metadata.creationTimestamp)' "${f}"
        yq -i 'del(.status)' "${f}"
    done
}
