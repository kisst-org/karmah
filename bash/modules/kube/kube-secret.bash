kube-secret::init-module() {
    init-parent-module kube
    add-module-summary "actions to work with kubernetes secrets"
    local use_action_varrefs=kube:cl,kube:ns,kube:res
    declare-action ksu  kube-secret-update      "update or create a kubernetes secret (kubectl apply)"
    declare-action ""   kube-secret-delete      "delete a kubernetes secret (kubectl delete)"
    declare-action ksg  kube-secret-get         "get the value of a kubernetes secret for use in following action"
    declare-action kspf kube-secret-print-field "prints the value of a kubernetes secret"
    declare-action ksd  kube-secret-diff        "prints the changes to a kubernetes secret"
    declare-action ksm  kube-secret-manifest    "prints the manifest of the secret to be created"
    declare-action kspy kube-secret-print-yaml  "print the data stored in a secret as yaml"
    declare-action kssf kube-secret-save-files  "save the data stored in a secret as file(s)"

    prepare-action-varref  kube:secrname     secret_name,name       "the name of a kubernetes secret to be used"
    prepare-action-varref  kube:secrfield    secret_field,field     "the name of the field in a kubernetes secret to be used"
    prepare-action-varref  kube:secrvalue    secret_value,value,val "a secret value which is generated, read, stored or printed"

    use-action-varrefs kube-secret-manifest   kube:secrname,kube:secrvalue,secret_field
    use-action-varrefs kube-secret-get        kube:secrname,kube:secfield
    use-action-varrefs kube-secret-delete     kube:secrname
    use-action-varrefs kube-secret-save-files kube:secrname
    use-action-varrefs kube-secret-print-yaml kube:secrname
}

kube-secret-manifest() {
    cat <<EOF
apiVersion: v1
data:
    ${secret_field}: $(echo -n ${secret_value} | base64)
kind: Secret
metadata:
    name: ${secret_name}
    namespace: ${kube_namespace}
type: Opaque
EOF
}

action::kube-secret-update() {
    log-verbose kube-secret "kubectl $(kubectl-options) apply -f -"

    kube-secret-manifest | kubectl $(kubectl-options) apply -f -
}

action::kube-secret-get() {
    # TODO: use function that handles dry-run
    local val=$(run-kubectl get secrets  ${secret_name} -o jsonpath="{.data.${secret_field}}")
    secret_value=$(echo -n $val| base64 -d)
}
action::kube-secret-delete() {
    run-kubectl $(kubectl-options) delete secret ${secret_name}
}

action::kube-secret-print-field() { action::kube-secret-get; echo $secret_value; }
action::kube-secret-diff()     { kube-secret-manifest | kubectl $(kubectl-options) diff -f -; }
action::kube-secret-manifest() { kube-secret-manifest; }

action::kube-secret-save-files() {
    local dir="${to_dir:-tmp}"
    log-info kube-secret "getting file(s) from secret $secret_name to directory $dir"
    local data=$(run-kubectl get secret $secret_name -o yaml | yq .data)
    if [[ $data == null ]]; then
        log-error kube-secret "no secret found with name $secret_name"
        exit 1
    fi
    mkdir -p $dir
    local line; for line in ${data//: /:}; do
        local name=${line/:*/}
        local content=${line//*:/}
        log-info kube-secret "saving    $dir/$name"
        echo  $content | base64 -d >$dir/$name
        run-verbose-cmd chmod 600 $dir/$name
    done
}

action::kube-secret-print-yaml() {
    log-info kube-secret "getting file(s) from secret $secret_name"
    local data=$(run-kubectl get secret $secret_name -o yaml | yq .data)
    if [[ $data == null ]]; then
        log-error kube-secret "no secret found with name $secret_name"
        exit 1
    fi
    local line; for line in ${data//: /:}; do
        local name=${line/:*/}
        local content=${line//*:/}
        echo $name: $(echo $content | base64 -d)
    done
}
