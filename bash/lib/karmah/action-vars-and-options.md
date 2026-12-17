# action-vars and action-options

concepts:
- `action-var`: an input variable for an action
  - identified by an `actref` that has format `pkg:name`
  - has a `varname`. In the action this will be `av_$varname`
  - the value can be set in several ways, usually using `karmah` per `target`
- `action-option`: a command-line option that is used by specific `action`s
  - like normal cli options, but has a powerful syntax to specific `action`s
  - identified by an `optref` that has format `pkg:name`
  - a `action-var` can

# adding action-vars to a specific action
If an action needs a very specific var, this can be added to an action in two ways
- directly
- using a reusable avref (action-var-ref)
```
add-action-var <action> <varname> <options> <summary>

declare-action-var <avref> <varname> <options> <summary>
use-action-var <action> <avrefs>
```

## directly adding an action-var to an action
```
add-action-var <action> <varname> <options> <summary>
```
- `action` should be the fullname of an action. If it is a `-` the last declared action is used.
- `varname` should be unique and clear, e.g. `kube_replicas`
- `options` may be ommitted (empty or `-`), or is a list of options, e.g. `replicas,rep,R`
- `summary` can be any text, but should be showable in a one-line summary


## declaring reusable action-vars for reuse in multiple actions
One can declare an action-var that will be used in one or more actions
```
declare-action-var <avref> <varname> <options> <summary>
```
- `avref` should be unique and not too long, e.g. `kube:ns`
- `varname` should be unique and clear, e.g. `kube_namespace`
- `options` may be ommitted (empty or `-`), or is a list op options, e.g. `namespace,ns`
- `summary` can be any text, but should be showable in a one-line summary

examples:
```
declare-action-var kube:cl   kube_cluster   cluster,cl     ...
declare-action-var kube:ns   kube_namespace namespace,ns   ...
declare-action-var kube:res  kube_resource  resource,res,r ...
declare-action-var kube:repl kube_replicas  replicas,rep,R ...
```

## using reusable action-vars for an action, using act-var-ref
An action can refer to one or more action-vars in several ways:
- setting the (local) var `use_action_vars` before the action is declared
- calling the `use-action-vars` function after the action is declared
  - as first argument one should specify the action name
  - as a shortcut, the value `-` means last declared action
```
# set a var that will be used in all following declare-action calls
local use_action_vars=kube-scale kube:cl,kube:ns

declare-action kg kube-get "get details on a kube resource

# explicitely add one or more vars to an action
use-action-vars kube-scale kube:res

# or using the dash shortcut
declare-action KS kube-scale "scale a workload"
use-action-vars - kube:res,kube:repl # - refers to kube-scale
```

# action-options
If an action needs an option, his can be added to an action in two ways
- directly
- using a reusable aoref (action-option-ref)
```
add-action-option <action> <aoref> <options> <summary>

declare-action-option <aoref> <options> <summary>
use-action-options <action> <aorefs>
```
The `action` can be either the name of an action or `@a` for the last declared action.

The `aoref` should be a unique name to reference the option with.
It can have several ways to specify:
- `<prefix>:<name>` use this literal value
- `<name>` use this name prefixed with the full action name
- `@r` use the full action name as prefix followed by the first optionname

In the action the value of a provided option can be retrieved using
`$(get-action-option-value <aoref>)`

For example
```
declare-action    KS  kube-scale                    "scale a workload"
use-action-option     kube-scale @r replicas,repl,R "the number of replicas"

action::kube-scale() {
    echo "the number of replicas is $(get-action-option-value replicas)"
}
```
