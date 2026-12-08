kube-work::init-module() {
    require-modules kube
    add-module-summary "helper actions to manage workloads, e.g. deployments"
    local use_action_vars=kube_cluster,kube_namespace,kube_resource=default
    declare-action KS   kube-scale        "scale resource(s) without changing source or deployment files"
    declare-action KR   kube-restart      "rollout restart resource(s)"
    declare-action kw   kube-watch        "watch target resources every 2 seconds"
    declare-action kww  kube-watch-window "watch target resources every 2 seconds in a separate window"
    declare-action kwc  kube-watch-close  "closes the separate window for watching"
    declare-action kst  kube-stern        "use stern to show logging of multiple pods"

    add-action-var kube-scale replicas nr R "specify number of replicas"
}

action::kube-restart()      { run-kubectl rollout restart $(calc-kube-resource workload); }
action::kube-scale()        { run-kubectl scale           $(calc-kube-resource workload) --replicas $(kube-calc-replicas);}
action::kube-watch-close()  { run-verbose-cmd kitten @ close-window --match cmdline:watch; }
action::kube-stern()        { run-verbose-cmd stern $(kubectl-options)  $(calc-kube-resource kube-stern);}

action::kube-watch() {
    run-verbose-cmd watch kubectl $(kubectl-options) get $(calc-kube-resource list)
}

action::kube-watch-window() {
    run-verbose-cmd kitten @ launch --type=window --keep-focus=yes --tab-title kube-watch --hold=no --copy-env --cwd current \
      watch kubectl $(kubectl-options) get $(calc-kube-resource list);
}

kube-calc-replicas() {
    if [[  $replicas == default ]]; then
        kall-method kube-default-replicas
    else
        echo $replicas
    fi
}
