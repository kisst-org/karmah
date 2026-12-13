# targets, actions, action-vars, action-options and karmah

High level definitions:
- `target`
  - at this moment a `target` is a path for a file or directory
  - for each `target` a list of 1 or more `action`s will be done
- `action`
  - for each `target` an `action` function is called
- `action-var`
  - a variabele that an `action` expects as input
  - the value can be set in several ways, usually using `karmah` per `target`
- `action-option`
  - a command-line option that is used by specific `action`s
  - like normal cli options, but has a powerful syntax to specific `action`s
- `karmah`
  - a mechanism to set `action-vars` and other variables per target
  - usually set in a `*.karmah` file of the target, or in the `init-karmah` function
- `target-var` (but no target options)
  - this can be used to check some mandatory vars
  - this can be used that some vars are cleared after each target is processed
  - there are no target options, just normal cli options, si

The normal highlevel workflow is:
1. init all modules
2. parse all cli argument, collecting targets, actions and options
3. for each target
  a. init the vars using the karmah files and `::init-karmah` method
  b. for each action
      - set/check the action-vars of that action
      - call the `action::...` function of that action
The actions, targets and options can be in any order, e.g


# targets

A target is just a filesystem path, which can be a file or directory.
When invoking karmah, the arg parser will parse each argument
- it will check if an argument is an option, command, action, etc
- if none if these apply, it checks if the argument is an existing file or directory, and append it to the `target_list`
If you have a path that has the same name as an action, command, option, etc, you can prepend the path with `./`.
This will ensure it is not recognized as such.

Each path will set a variable `target_path`.
In several places a `target_name` is used, which defaults to the `target_path`


# actions

Each action should have a unique name, consisting of lowercase letters and dashes (`-`).
It should not start with a dash, to not be confused with an option.
An action may have a short name, usually one or a few letters.
If the action may have some significant effects, the short name should be in all uppercase, to emphasize to be careful.

Example of some actions:
```
  D    deploy            render to deployed/manifests and optionally deploy to kubernetes
  r    render            render manifests to --to <path> (default tmp/manifests)
  u    update            update source files with expressions from --update or --version
  hd   helm-diff         run diff for target vs helm deployed manifests
  HU   helm-upgrade      run helm upgrade --install for target
  kw   kube-watch        watch target resources every 2 seconds
  kl   kube-log          show logging of a pod
  klf  kube-log-follow   follow logging of a pod
  KS   kube-scale        scale resource(s) without changing source or deployment files
  KR   kube-restart      rollout restart resource(s)
  kenv kube-env          show the environment vars of a pod (run env in a shell)
```
Each action belongs to a module.
The name of the action should still be unique over all modules.
The module does influence some other behaviour regarding action vars and action options.

An action usually is declared in the `::init-module` function of a module, using
```
declare-action KR   kube-restart      "rollout restart resource(s)"
```
The definition of the action is the bash function defition with `action::` followed by the action name.
For example (as a nice one-liner):
```
action::kube-restart()      { run-kubectl rollout restart $(calc-kube-resource workload); }
```
An action can be augmented with action-vars and action-options, using
```
  add-action-var     <act> <vardef>   ...
  add-action-option  <act> <optdef>   ...
  add-action-param   <act> <paramdef> ...
```
There is a special `prepare-...` and `use-...` mechanism for reusing the same action-vars for many actions.


# action options

- optional values for an action
- documents options used by an action
- can be used by action var
- can be used with `$(get-action-opt optname)`
- ??? maybe set a var???
- action flag needs design, e.g.
  - `--yes`
  - `--terminal-pane`, `--pane` `--tp`

Questions:
- do we want normal cli options per action, e.g. `--deploy:verbose`????
- what to de with subactions like `deploy_actions`, and `helm-update`


# action param

can be passed as argument `$1` or as `local var`
needs design

# action vars
An action var describes the desired input (as bash vars) for an action.
Typically these vars defined in the karmah.
Before running the action the action-vars will be checked.

An action var is added to an action with
```
add-action-var <action> <vardef> <options> "<summary>"
```
The parameters are:
- `<action>` the action to which the var should be added
  - if this is `-` the name of the  previously declared action is used
- `<vardef>` the name of the var, with some special syntax
  - `varname=...` the part after the assignment is used as default
  - `+varname` the action-var is mandatory (but may be an empty string)
  - `++varname` the action-var is mandatory and may not be empty
- `<optdef>` options with which the action-var can be overridden
  - if this is `-` or the empty string `""`, options can not be used
  - this can be a comma separated list of one or more options, eg. `resource,res,r`
  - the special name `=` is replaced by the name of the action-var, e.g. `add-action-var - resource =,res,r ...`
  - the typical use would be `add-action-var - <name> = ...` to have just an option with the name of the var.

## overriding an action-var and using default values
The value of an action var can be overridden if desired, using action-options or environment variables

Let's assume an action `kube-watch` with a var `resource` in the `kube-work` module with the parent module `kube`
- with options provided in the cli
  - `--kube-watch:resource  # specific for the action`
  - `--kube-work:resource   # specific for the module`
  - `--kube:resource        # specific for the parent module`
  - `--resource             # generic`
  - this is only used if an option name is specified in `add-action-var`
- with environments vars, when invoking the cli multiple times
    - `KARMAH_ACTION_VAR_KUBE_WATCH_RESOURCE  # specific for the action`
    - `KARMAH_ACTION_VAR_KUBE_WORK_RESOURCE   # specific for the module`
    - `KARMAH_ACTION_VAR_KUBE_RESOURCE        # specific for the parent module`
    - `KARMAH_ACTION_VAR_RESOURCE             # generic`
    - KARMAH_AV_mod_var
    - this can be disabled using `action_override_with_env` or a function `change-action-var-override-env` (needs further design)
- with vars defined in karmah
  - `kube_watch_resource   # specific for action`
  - `kube_res_resource     # specific for module (kube-res)`
  - `kube_resource         # specific for parent module`
If any of these overrides are found there will be a new `local resource=<override>`, local to that action.
Otherwise the `resource` variable is not changed.

After this step, it is checked if the action-var is missing (or empty).
In that case it will look for a default value in the following vars:
- `default_action_var_kube_watch_resource   # action level`
- `default_action_var_kube_work_resource    # module level`
- `default_action_var_kube_resource         # parent module level level`
- `default_action_var_resource              # generic`
- from a the vardef `resource=all` for that action-var
If any of these default are found a `local resource=...` will be added, local for that action.

After all this steps a check is done if the var is mandatory and exists (and optionally is not empty)


# karmah

`karmah` will use the `target_path` to define extra variables:
- if the `target_path` is a directory, is will look for a `*.karmah` file in that directory
  - `karmah_dir` is the same as the `target_path`
  - `karmah_file` is the `*.karmah` in that directory
- if the `target_path` is a file, it will use that file
  - `karmah_dir` is the directory of the `target_path`
  - `karmah_file` is the `target_path`
`karmah` will load (bash source) that `karmah_file`.
This could define a `karmah_klass` (otherwise it will use the `base` klass).
It will then run the `::init-karmah` method of that klass.
-

# target vars

There are some special mechanism for vars per target:
- `target_mandatory_var[]` is an array:
  - the `karmah_klass` of a target can decide what variables are mandatory
  - it will usually be set in the `init-karmah` method
  - it will usually be variables that are used by many actions, e.g. `kube_cluster`
  - it can also be organisation specific variables like `appname` or `postfix`
- `target_local_var[]`
  - these are variables that must be "cleared" for each target
  - these variables are declared as local before the `init-target`, because the init might fill them
  - these are usually declared in a `init-module`
  - they can be used for passing info between actions, e.g.
    - `used_paths` and `changed_paths` with the `helm-template` action, can be added with the `git-commit` action
    - `secret_value` can be read with a `bao` action, and then store with a `kube-secret` action
  - these will typically only be used by very specific actions

 Is there a use case for target_var_default....?????


# no specific target options

There are no target options.
At this moment there does not seem a good story how these should work or when they are needed.
Normal cli options seem to be sufficient.

Some options are specific for (all) targets
- `--skip-if <func>` will skip a target if the function returns `true`
- `--only-if <func>` will skip a target if the function does not return `true`
This option is evaluated after the karmah is initialized, because this may influence the function


# prepared vars

prepare-action-var = helm_release val
prepare-action-var =,g  grep            pat
prepare-action-var = ttl                     duration

prepare-action-option
prepare-action-flag

action_option_is_flag

use-prepared-action-vars kube:kube_cluster,...


Module: common-action-vars: uniforme summary en shorts
module_alias=common??? better be explicite
prepare-action-var common:grep
- output o
- grep g
- timeout
- message m
- text t
- bg,
- token
prepared_action_vars_modules_path???




# order of actions, targets and options

The actions, targets and options can be in any order, e.g
```
./karmah apps/petshop/tst kube-restart kube-watch --resource frontend
    # or
./karmah --resource frontend kube-restart kube-watch apps/petshop/tst
```
both run the `kube-restart` and `kube-watch` action for the `frontend` workload of the `apps/petshop/tst` target.
Thus the `--resource` option will be used in any action that knows that option.

If there is any confusion about an option, one can prefix the option with the module name, or action name of the intended actions.
For example both the openbao `bao` module and the kubernetes `kube` module have a concept of a namespace.
In general these will be set by the karmah of the target, and not specified as option.
To be specific one prefix the module, e.g. `bao:namespace` and `kube:namespace`, to avoid confusion.

Similary one can specify specific actions, e.g
```
./karmah apps/petshop/tst kube-restart kube-watch --kube-restart:resource frontend --kube-watch:resource all
```
One can even use short names for both actions and options, e.g.
```
./karmah apps/petshop/tst KR kw --KR:r fe --kw:r all
````

If an action is called multiple times, one can specify which instance of the action is desired.
This is an example of the `kube-scale` (`KS`) action that has a `resource` and a `replicas` option.
```
./karmah apps/petshop/tst kube-scale kube-scale --KS^1:resource fe --KS^1:replicas=1 --KS^2:resource be --KS^2:replicas=5
```
This becomes a bit complex, but should still work whatever order the arguments are in.

Instead of using an index of the action, you can also specify a specific action id, e.g.
```
./karmah apps/petshop/tst KS^fe KS^be --KS^fe:resource fe --KS^fe:replicas=1 --KS^be:resource be --KS^be:replicas=5
```



# detailed flow
forall targets
- init-target-func,
  - load karmah file
  - karmah klass init
- check target_skip var
- check skip-if
- check only-if
- local target_local_vars
- check mandatory vars
- run-target-func
- check abort
- cleanup-func
- unset target_unset_vars?
