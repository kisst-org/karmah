cert-man::init-module() {
    require-modules kube

    add-module-summary "actions to work with cert-manager cli cmctl"

    local use_action_vars=++kube:cluster,++kube:namespace
    declare-action cis cmctl-inspect-secret "inspect (show) the details of a certificate stored in a secret"
    add-action-var - cert:secret @n,s "the name where the secret is stored"

    declare-action cr  cmctl-renew          "renew a certificate"
    add-action-var - cert:name   @n,n "the name of a certificate"
}

action::cmctl-inspect-secret() {
    action-log info "running cmctl inspect secret for $target_name"
    local context="$(kall-method kube-cluster-context $av_kube_cluster)"
    run-verbose-cmd cmctl inspect secret --context $context --namespace $av_kube_namespace $av_cert_secret || true
}

action::cmctl-renew() {
    action-log info "running cmctl renew"
    local context="$(kall-method kube-cluster-context $av_kube_cluster)"
    run-verbose-cmd cmctl renew --context $context --namespace $av_kube_namespace $av_cert_name
}
