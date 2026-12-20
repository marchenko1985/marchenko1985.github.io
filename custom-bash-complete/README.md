# Complete a kubectl status function with Bash Tab completion

I kept typing a long `kubectl` and `jq` pipeline to check which containers were ready. Here each deployment is labeled `app=<deployment-name>`. The old pipeline selected only the first pod, hiding differences during a rollout.

![Tab completion for po-kube, step 1](bash_autocomplete.gif)

Define the function and its completion in a sourced Bash startup file.

```bash
po-kube() {
    kubectl get pods -l "app=$1" -o json |
        jq '[.items[] | .metadata.name as $pod | .status.containerStatuses[]? |
            {pod: $pod, name, ready, state: (.state | keys[0])}]'
}

_po_kube() {
    COMPREPLY=()
    [[ $COMP_CWORD == 1 ]] || return 0
    local names
    names=$(kubectl get deployments -o jsonpath='{.items[*].metadata.name}') || return 0
    COMPREPLY=( $(compgen -W "$names" -- "$2") )
}
complete -F _po_kube po-kube
```

Type `po-kube s` and press Tab. In my namespace the candidates were `sms-api` and `spam-api`. Both calls use the current context and namespace. If completion works but the result is empty, check the pod labels and whether container status is available.
