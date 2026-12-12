
kube-es::init-module() {
    init-parent-module kube
    add-module-summary "actions to work with kubernetes external secrets"
    local use_action_vars=kube_cluster,kube_namespace,kube_resource=default

    declare-action kes  kube-es-sync      "sync external secrets"
    declare-action kesw kube-es-wait      "wait till external secret is synced"
}

action::kube-es-sync()    { run-kubectl annotate $(calc-kube-resource es) force-sync=$(date +%s) --overwrite; }
action::kube-es-wait()    {
    local es=$(calc-kube-resource es)
    log-info kube "waiting for external secret $es to be Ready"
    run-kubectl wait $es --for=condition=Ready;
}
