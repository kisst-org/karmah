kube-exec::init-module() {
    require-modules kube
    add-module-summary "helper actions to execute commands on a pod"
    local use_action_vars=kube_cluster,kube_namespace,kube_resource=default

    declare-action kenv kube-env          "show the environment vars of a pod (run env in a shell)"
    declare-action kup  kube-uptime       "run the uptime commando on a pod"
    declare-action ke   kube-exec         "execute a command on a pod of a resource"
    declare-action kei  kube-exec-it      "execute interactive command on a pod of a resource"

    add-action-var kube-exec kube_exec_cmd cmd "" "command to run with kube-exec"
}


action::kube-exec()       { run-kubectl exec     $(calc-kube-resource pod) -- ${kube_exec_cmd:-ps aux}; }
action::kube-env()        { run-kubectl exec     $(calc-kube-resource pod) -- sh -c env; }
action::kube-uptime()     { run-kubectl exec     $(calc-kube-resource pod) -- uptime; }
action::kube-exec-it()    { run-kubectl exec -it $(calc-kube-resource pod) -- sh; }
