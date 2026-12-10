az-aks::init-module() {
    add-module-summary "helper actions to work with kubernetes"
    prepare-action-var "" az_resource_group rg    "the azure resource group"
    prepare-action-var "" az_aks_cluster    cl    "the azure AKS cluster"
    prepare-action-var "" az_aks_nodepools  pools "the node pools in the AKS cluster"

    local use_action_vars=az_resource_group,az_aks_cluster

    declare-action AKNIU  az-aks-nodepool-image-upgrade        "upgrade the OS nodeImage used in all the nodepools"
    declare-action akniv  az-aks-nodepool-image-version        "show the version of the nodeImage used in the nodepool(s)"
    # declare-action aknis  az-aks-nodepool-image-status         "show the actual and latest version of the nodeImage used in the nodepool(s)"
    declare-action aknliv az-aks-nodepool-latest-image-version "show the version of the nodeImage used in the nodepool(s)"
    use-action-vars - az_aks_nodepools
}

action::az-aks-nodepool-image-version() {
    log-info az-aks "getting nodepool image version for $target_name"
    local pool; for pool in ${az_aks_nodepools//,/ }; do
        echo -n "$pool:  "
        run-verbose-cmd az "aks nodepool show -g $az_resource_group --cluster-name $az_aks_cluster --name $pool | jq .nodeImageVersion"
    done
}

action::az-aks-nodepool-latest-image-version() {
    log-info az-aks "getting nodepool latest upgradeable image version for $target_name"
    local pool; for pool in ${az_aks_nodepools//,/ }; do
        echo -n "$pool:  "
        run-verbose-cmd az "aks nodepool get-upgrades -g $az_resource_group --cluster-name $az_aks_cluster --name $pool | jq .latestNodeImageVersion"
    done
}
action::az-aks-nodepool-image-upgrade() {
    log-info az-aks "upgrading nodepool image version for $target_name to newest version"
    run-verbose-cmd az "aks upgrade --node-image-only -g $az_resource_group --name $az_aks_cluster"
}
