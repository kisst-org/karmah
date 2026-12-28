kube-work::init-module() {
    init-parent-module kube
    add-module-summary "actions to manage workloads, e.g. pods or deployments"
    local skip_av_checks=${karmah_skip_av_checks:-true} # speedup, unless explicitely set

    local use_action_vars=++kube:cluster,++kube:namespace,kube:resource
    declare-action KS   kube-scale        "scale resource(s) without changing source or deployment files"
    declare-action KR   kube-restart      "rollout restart resource(s)"
    declare-action kw   kube-watch        "watch target resources every 2 seconds"
    declare-action kww  kube-watch-window "watch target resources every 2 seconds in a separate window"
    declare-action kwc  kube-watch-close  "closes the separate window for watching"
    declare-action kst  kube-stern        "use stern to show logging of multiple pods"
    declare-action kl   kube-log          "show logging of a pod"
    declare-action klf  kube-log-follow   "follow logging of a pod"
    declare-action kpip kube-pod-ip       "show pods with IP"
    declare-action kpn  kube-pod-node     "show pods with node"

    add-action-var kube-scale kube:replicas @n,R "specify number of replicas"
}

get-latest-pod-name() { run-kubectl get pods --sort-by .status.startTime -o name "$@"  | tail -1; }

action::kube-restart()      { run-kubectl rollout restart $(calc-kube-resource workload); }
action::kube-scale()        { run-kubectl scale           $(calc-kube-resource workload) --replicas $(kube-calc-replicas);}
action::kube-watch-close()  { run-verbose-cmd kitten @ close-window --match cmdline:watch; }
action::kube-stern()        { run-verbose-cmd stern $(kubectl-options)  $(calc-kube-resource kube-stern);}
action::kube-log()          { run-kubectl logs     $(calc-kube-resource pod);}
action::kube-log-follow()   { run-kubectl logs     $(calc-kube-resource pod) --follow;} # see https://external-secrets.io/latest/introduction/faq/
action::kube-pod-ip()       { run-kubectl get pods -o custom-columns='NAME:metadata.name,IP:status.podIP';}
action::kube-pod-node()     { run-kubectl get pods -o custom-columns='NAME:metadata.name,IP:spec.nodeName';}

action::kube-watch() {
    run-verbose-cmd watch kubectl $(kubectl-options) get $(calc-kube-resource list)
}

action::kube-watch-window() {
    run-verbose-cmd kitten @ launch --type=window --keep-focus=yes --tab-title kube-watch --hold=no --copy-env --cwd current \
      watch kubectl $(kubectl-options) get $(calc-kube-resource list);
}

kube-calc-replicas() {
    if [[  $av_replicas == default ]]; then
        kall-method kube-default-replicas
    else
        echo $av_replicas
    fi
}
