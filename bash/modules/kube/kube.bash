kube::init-module() {
    add-module-summary "helper actions to work with kubernetes"
    prepare-action-var "" kube_cluster   name "the kubernetes cluster to be used"
    prepare-action-var "" kube_namespace ns   "the kubernetes namespace to be used"
    prepare-action-var r  kube_resource  res  "the kubernetes resource to be used"
    local use_action_vars=kube_cluster,kube_namespace,kube_resource=default
    # add-option-fallback kube-namespace namespace ns

    declare-action kl   kube-log          "show logging of a pod"
    declare-action klf  kube-log-follow   "follow logging of a pod"
    help_level=expert
    declare-action kpip kube-pod-ip       "show pods with IP"
    declare-action kpn  kube-pod-node     "show pods with node"
    # action_uses_unknown_args[kubectl]=true
    declare-action k   kubectl            "generic kubectl in the right cluster and namespace of all targets"
    #declare-action ks  kube-status    "show status of relevant resources"

    add-flag-option A all-namespaces  "search all namespaces"
    # prepare-action-vars-for-actions resource kube-watch,kube-watch-window,kube-es-sync # TODO: almost all actions????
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


action::kube-log()        { run-kubectl logs     $(calc-kube-resource pod);}
action::kube-log-follow() { run-kubectl logs     $(calc-kube-resource pod) --follow;} # see https://external-secrets.io/latest/introduction/faq/
action::kube-pod-ip()     { run-kubectl get pods -o custom-columns='NAME:metadata.name,IP:status.podIP';}
action::kube-pod-node()   { run-kubectl get pods -o custom-columns='NAME:metadata.name,IP:spec.nodeName';}

get-latest-pod-name() { run-kubectl get pods --sort-by .status.startTime -o name "$@"  | tail -1; }

calc-kube-resource() {
    local kind=$1 res=${kube_resource:-default} result=""
    local resvar=${res//\//_}; resvar=${resvar//,/__} # replace / and , with _ for a varname
    log-debug kube "looking up kube resource $res for action $action"
    # first check simple var names that would typically be set in a *.karmah file
    local varname; for varname in ${action//-/_}_resource_${resvar} kube_${resvar}_${kind}; do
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
