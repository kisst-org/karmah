kube::init-module() {
    require-modules actions
    add-module-summary "helper actions to work with kubernetes"
    prepare-action-var kube:cluster    @n,cl     "the kubernetes cluster to be used"
    prepare-action-var kube:namespace  @n,ns     "the kubernetes namespace to be used"
    prepare-action-var kube:resource   @n,res,r  "the kubernetes resource to be used"
    prepare-action-var manifest:basedir  @n,to  "base directory where manifests are rendered"
    prepare-action-var manifest:subdir   @n     "path after base directory where manifests are rendered"

    local use_action_vars=++kube:cluster,++kube:namespace,kube:resource
    declare-action k   kubectl            "generic kubectl in the right cluster and namespace of all targets"
    #declare-action ks  kube-status    "show status of relevant resources"

    add-flag-option A all-namespaces  "search all namespaces"
}

calc-kube-manifest-dir() { echo "$1/${av_manifest_subdir:-$av_kube_cluster/$av_kube_namespace}"; }


kubectl-options() { base::kube-cluster-kubectl-options $av_kube_cluster; }
base::kube-cluster-kubectl-options() {
    local cluster=$1
    local context="$(kall-method kube-cluster-context $av_kube_cluster)"
    local cfg="$(kall-method kube-cluster-config $av_kube_cluster)"
    local opt=""
    if [[ $cfg != default ]]; then
        opt="--kubeconfig $cfg " # extra space at end
    fi
    opt+="--context ${context} -n $av_kube_namespace"
    echo $opt
}
base::kube-cluster-config()  { echo default; } # means it will not use a explicit config file
base::kube-cluster-context() { echo $1; }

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

calc-kube-resource() {
    local kind=$1 res=${av_kube_resource:-default} result=""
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

# simple fallback, if karmah-klass has no specfic method
base::calc-kube-resource() {
    case $1 in
        list/default) echo all;;
        *)            echo $1;;
    esac
}
