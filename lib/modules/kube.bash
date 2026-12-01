kube::init-module() {
    add-module-summary "helper actions to work with kubernetes"
    add-karmah-var "" kube_cluster   name "The kubernetes cluster to be used"
    add-karmah-var "" kube_namespace ns   "The kube namespace"
    add-karmah-var r  kube_resource  res  "specify a resource"
    use_karmah_vars=kube_cluster,kube_namespace,kube_resource:=default
    add-option-fallback kube-namespace namespace ns

    # local action_params="..."
    declare-action kw   kube-watch        "watch target resources every 2 seconds"
    declare-action kl   kube-log          "show logging of a pod"
    declare-action klf  kube-log-follow   "follow logging of a pod"
    declare-action KS   kube-scale        "scale resource(s) without changing source or deployment files"
    declare-action KR   kube-restart      "rollout restart resource(s)"
    declare-action kenv kube-env          "show the environment vars of a pod (run env in a shell)"
    help_level=expert
    declare-action kww  kube-watch-window "watch target resources every 2 seconds in a separate window"
    declare-action kwc  kube-watch-close  "closes the separate window for watching"
    declare-action KED  kube-edit         "edit a resource"
    declare-action kg   kube-get          "get a resource"
    declare-action kgy  kube-get-yaml     "get a resource in yaml output"
    declare-action kbak kube-backup       "backup specified resources"
    declare-action kds  kube-describe     "describe a resource"
    declare-action kev  kube-events       "show the events of a resource"
    declare-action kes  kube-es-sync      "sync external secrets"
    declare-action kesw kube-es-wait      "wait till external secret is synced"
    declare-action kup  kube-uptime       "run the uptime commando on a pod"
    declare-action kpip kube-pod-ip       "show pods with IP"
    declare-action kpn  kube-pod-node     "show pods with node"
    action_uses_unknown_args[kubectl]=true
    declare-action k   kubectl            "generic kubectl in the right cluster and namespace of all targets"
    #declare-action ks  kube-status    "show status of relevant resources"
    declare-action ke  kube-exec          "execute a command on a pod of a resource"
    declare-action kei kube-exec-it       "execute interactive command on a pod of a resource"
    declare-action kst kube-stern         "use stern to show logging of multiple pods"
    declare-action kgm kube-get-manifests "get current manifests from cluster to --to <path> (default) deployed/manifests"

    add-flag-option A all-namespaces  "search all namespaces"
    add-karmah-var R replicas nr  "specify number of replicas"
    add-karmah-vars-for-actions replicas kube-scale

    add-karmah-var "" kube_exec_cmd cmd "command to run with kube-exec"
    add-karmah-vars-for-actions kube_exec_cmd kube-exec
    # add-karmah-vars-for-actions resource kube-watch,kube-watch-window,kube-es-sync # TODO: almost all actions????
}

kubectl-options() { base::kube-cluster-kubectl-options $kube_cluster; }
base::kube-cluster-kubectl-options() {
    local cluster=$1
    local context="$(kall-method kube-cluster-context $cluster)"
    local cfg="$(kall-method kube-cluster-config $cluster)"
    local opt=""
    if [[ $cfg != default ]]; then
        opt="--kubeconfig $cfg " # extra space at end
    fi
    opt+="--context ${context} -n $kube_namespace"
    echo $opt
}

run-kubectl() {
    if $(get-option-value all-namespaces false); then
        run-verbose-cmd kubectl $(kubectl-options) "${@}" --all-namespaces
    else
        run-verbose-cmd kubectl $(kubectl-options) "${@}"
    fi
}

action::kubectl() {
    log-info kube "kubectl $target_name"
    # TODO: would be nice if we could use calced resource somewhere
    run-kubectl "$@"
}

action::kube-get-manifests() {
    log-info kube "kube get manifests  ${target_name} to ${manifest_dir}"
    run-verbose-cmd rm -rf ${manifest_dir}
    run-verbose-cmd mkdir -p ${manifest_dir}
    run-verbose-cmd kubectl $(kubectl-options) get deploy,svc,sts,cm,ingress -o yaml \| split-yaml-items-into-files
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
    local manifest_dir="$(get-option-value to "tmp/backup-$(date -Idate)/$kube_context")" # TODO: better option than context
    local res; for res in ${kube_resource//,/ }; do
        log-info kube.backup "backing up $res to $manifest_dir"
        run-kubectl get $res "${@}" -o yaml| split-yaml-items-into-files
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

action::kube-watch() {
    run-verbose-cmd watch kubectl $(kubectl-options) get $(kube-calc-resource list)
}
action::kube-watch-window() {
    run-verbose-cmd kitten @ launch --type=window --keep-focus=yes --tab-title kube-watch --hold=no --copy-env --cwd current \
      watch kubectl $(kubectl-options) get $(kube-calc-resource list);
}
action::kube-watch-close()  { run-verbose-cmd kitten @ close-window --match cmdline:watch; }

action::kube-edit()       { run-kubectl edit     $(calc-kube-resource any); }
action::kube-get()        { run-kubectl get      $(calc-kube-resource any); }
action::kube-get-yaml()   { run-kubectl get      $(calc-kube-resource any) -o yaml; }
action::kube-describe()   { run-kubectl describe $(calc-kube-resource any); }
action::kube-events()     { run-kubectl events   $(calc-kube-resource any); }
action::kube-es-sync()    { run-kubectl annotate $(calc-kube-resource es) force-sync=$(date +%s) --overwrite; }
action::kube-es-wait()    { run-kubectl wait     $(calc-kube-resource es) --for=condition=Ready; }

action::kube-exec()       { run-kubectl exec     $(calc-kube-resource pod) -- ${kube_exec_cmd:-ps aux}; }
action::kube-env()        { run-kubectl exec     $(calc-kube-resource pod) -- sh -c env; }
action::kube-uptime()     { run-kubectl exec     $(calc-kube-resource pod) -- uptime; }
action::kube-exec-it()    { run-kubectl exec -it $(calc-kube-resource pod) -- sh; }
action::kube-log()        { run-kubectl logs     $(calc-kube-resource pod);}
action::kube-log-follow() { run-kubectl logs     $(calc-kube-resource pod) --follow;} # see https://external-secrets.io/latest/introduction/faq/

action::kube-restart()    { run-kubectl rollout restart $(calc-kube-resource workload); }
action::kube-scale()      { run-kubectl scale           $(calc-kube-resource workload) --replicas $(kube-calc-replicas);}


action::kube-pod-ip()     { run-kubectl get pods -o custom-columns='NAME:metadata.name,IP:status.podIP';}
action::kube-pod-node()   { run-kubectl get pods -o custom-columns='NAME:metadata.name,IP:spec.nodeName';}
action::kube-stern()      { run-verbose-cmd stern $(kubectl-options)  $(kube-calc-resource kube-stern);}

kube-calc-replicas() {
    if [[  $replicas == default ]]; then
        kall-method kube-default-replicas
    else
        echo $replicas
    fi
}

kube-calc-resource() {
    local kube_action=$1 defaults="${2:-}"
    local result=""
    local resources=${kube_resource:-default}
    local res; for res in ${resources//,/ }; do
        result+=" $(kall-method calc-resource-${kube_action} $res)"
    done
    result=$(echo $result) # trim spaces
    echo ${result// /,}
}

get-latest-pod-name() { run-kubectl get pods --sort-by .status.startTime -o name "$@"  | tail -1; }

calc-kube-resource() {
    local kind=$1 res=${kube_resource:-default} result=""
    log-debug kube "looking up kube resource $res for action $action"
    # first check simple var names that would typically be set in a *.karmah file
    local varname; for varname in ${action//-/_}_resource_${res//\//_} kube_${res//\//_}_${kind}; do
        if [[ -z $result ]]; then
            log-debug kube "checking var $varname"
            result=${result:-${!varname:-}}
        fi
    done
    # next check a method of a karmah_klass
    local name; for name in ${kind}/${res} $res; do
        if [[ -z $result ]]; then
            log-debug kube "checking calc-kube-resource method with $name"
            result=${result:-$(kall-method calc-kube-resource $name)}
        fi
    done
    # finally just use the resource as provided
    result=${result:-$res}
    log-debug kube "found kube resource $result"
    # special latest-pod mechanism
    if [[ $result == latest-pod:* ]]; then
        local selector=${result/latest-pod:/}
        if [[ -z $selector ]]; then
            get-latest-pod-name
        else
            get-latest-pod-name --selector=$selector
        fi
    else
        echo $result
    fi
}

base::calc-kube-resource() { echo $kube_resource; } # simple fallback, if karmah-klass has no method
