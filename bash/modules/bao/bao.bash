bao::init-module() {
    add-module-summary "actions to work with bao"

    # see https://openbao.org/docs/concepts/duration-format/

    prepare-action-var bao:vault         @n    "the vault to use"
    prepare-action-var bao:path          @n    "the path to copy or diff"
    prepare-action-var bao:other_vault   @n    "the other vault to copy from or compare with"
    prepare-action-var bao:other_path    @n    "the other path to copy or diff from"
    prepare-action-var bao:ttl           @n     "set the ttl voor a token, e.g. 30m of 0d"
    prepare-action-var bao:addr          @n     "address/url to use for openbao"
    prepare-action-var bao:grep          @n,g   "get/grep a pattern/field from the lookp info"

    local use_action_vars=bao:vault
    declare-action b   bao        "run any bao cmd"
    declare-action bli bao-login  "login and store the token in a file"
    declare-action blo bao-logout "remove the file with the login token"
    declare-action blv bao-login-vars  "show the vars you can export"

    local use_action_vars=bao:vault,bao:path
    declare-action bpy  bao-path-yaml      "get the values of path and show in yaml format"
    declare-action bpx  bao-path-export    "get the values of path and show in format to export env vars"

    local use_action_vars=bao:vault,bao:path,bao:other_vault,bao:other_path
    declare-action bpd  bao-path-diff      "compare the values of a path with another vault"
    declare-action BPCF bao-path-copy-from "copy secret from a path in other vault"
}

#######################
# login
action::bao-login() {
    local bao_token_file=${bao_token_file:-./tmp/bao/${bao_vault}.token}
    if [[ -f $bao_token_file ]]; then
        local answer
        read -p "token file $bao_token_file already exist, do you want to login anyway [Y/n]? " answer
        if [[ "${answer}" == n ]] ;then
            log-info bao "Stopping bao login"
            exit 1
        fi
    fi
    $bao_login_dialog_func
    # echo "Enter password for ${bao_login_params} (will not been shown):"
    local token=$(run-bao-tokenless login $bao_login_options  -no-store -field token  $bao_login_params) # 2>/dev/null)
    mkdir -p $(dirname ${bao_token_file})
    run-verbose-cmd echo $token \| tee ${bao_token_file}
    run-verbose-cmd chmod 600 ${bao_token_file}
    log-info bao "token saved to $bao_token_file"
}

action::bao-logout() { rm -f $bao_token_file; } # TODO: revoke token

action::bao-login-vars() {
    local opt=$($bao_calc_vault_options_func $bao_vault)
    local bao_addr=$(kall-method bao-vault-addr $bao_vault)
    local bao_namespace=$(kall-method bao-vault-ns $bao_vault)
    log-info bao "export the following vars. This can be done with:"
    log-info bao "    eval \$($climah_prog_path $target_path bao-login-vars -q)"
    echo export VAULT_ADDR=${bao_addr}
    echo export VAULT_TOKEN=$(<$bao_token_file)
    if [[ ! -z ${bao_namespace:-} ]]; then
        echo export VAULT_NAMESPACE=${bao_namespace}
    fi
}

calc-bao-token() {
    local vault=$1
    local bao_token_file=./tmp/bao/${vault}.token
    local bao_token_var=BAO_TOKEN_${vault//-/_}
    bao_token_var=${bao_token_var^^}
    if [[ ! -z ${!bao_token_var:-} ]]; then
        log-debug bao "using token var $bao_token_var"
        echo ${!bao_token_var}
    elif [[ -f ${bao_token_file:-.} ]]; then # the . dir is never a file
        log-debug bao "using token file  $bao_token_file"
        # use token from login mechanism
        echo $(<$bao_token_file)
    elif [[ -z ${VAULT_TOKEN:-} ]]; then
        echo $VAULT_TOKEN
    else
        log-error bao "could not determine bao token, either set {bao_token_var:-VAULT_TOKEN} or do a bao-login action"
    fi
}


run-bao() { VAULT_TOKEN=$(${calc_bao_token_func:-calc-bao-token} $bao_vault) run-bao-tokenless "$@"; }
run-bao-tokenless() {
    local cmd=$1; shift  # the cmd can be multiple words, like "kv list" that need to come before the options
    local opt=$(kall-method bao-vault-options $bao_vault)
    run-verbose-cmd bao $cmd $opt "$@"
}


action::bao() { local cmd="$1"; shift; run-bao "${cmd//-/ }" "$@"; }
action::bao-path-yaml() { run-bao "kv get" -field=data -format=yaml $bao_path; }

action::bao-path-export() {
    prepare-action-var =  bao_other_path  path  "the other path to copy or diff from"
    log-info bao "export the following vars. This can be done with:"
    log-info bao "    eval \$($climah_prog_path $target_path bao-path-export -q)"
    run-bao "kv get" -field=data -format=yaml $bao_path | sed -e "s/'/'\\\\''/g" -e "s/: /='/" -e 's/^/export /' -e "s/$/'/"
}

bao::get-json() { local path=$1; run-bao "kv get" -format=json -field=data $path; }
bao::put-json() { local path=$1; run-bao "kv put" $path -; }

action::bao-path-diff() {
    local json_from=$(bao_vault=$bao_other_vault bao::get-json $bao_other_path)
    local json_to=$(bao::get-json $bao_path)
    # local yaml1=$(run-bao "kv get" -field=data -format=yaml $bao_path)
    # local yaml2=$(bao_vault=$bao_other_vault run-bao "kv get" -field=data -format=yaml $bao_other_path)
    if [[ "$json_from" == "$json_to" ]]; then
        action-log info "identical $bao_other_vault/$bao_other_path and $bao_vault/$bao_path"
    else
        action-log info "different $bao_other_vault/$bao_other_path and $bao_vault/$bao_path"
        diff -w <(echo "$json_from" | yq -P ) <(echo "$json_to" | yq -P ) || true
        if [[ $? == 0 ]]; then
            echo "    probably only json whitespace formatting differences"
        fi
        # diff -r <(printf "%s\n" "$yaml1") <(printf "%s\n" "$yaml2")
    fi
}

action::bao-path-copy-from () {
    local json_from=$(bao_vault=$bao_other_vault bao::get-json $bao_other_path)
    local json_to=$(bao::get-json $bao_path)
    if [[ "$json_from" == "$json_to" ]]; then
        action-log info "skipping identical copy $bao_other_vault/$bao_other_path to $bao_vault/$bao_path"
    else
        action-log info "copying $bao_other_vault/$bao_other_path to $bao_vault/$bao_path"
        echo $json_from | bao::put-json $bao_path
    fi
}
base::bao-vault-options() {
    local vaultname=$1
    local ns="$(kall-method   bao-vault-ns   $vaultname)"
    local addr="$(kall-method bao-vault-addr $vaultname)"
    if [[ -z $ns ]]; then
        echo "-address $addr"
    else
        echo "-address $addr -ns $ns"
    fi
}
