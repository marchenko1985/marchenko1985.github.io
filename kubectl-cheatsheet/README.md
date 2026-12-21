# Check kubectl context and change a deployment

Start by checking the context, namespace and container names. `use-context` and `set-context` persist across commands.

```bash
kubectl config get-contexts -o name
kubectl config current-context
kubectl config use-context my-cluster-name
kubectl config set-context --current --namespace=dev
kubectl get deployment acme -o yaml
```

These are independent examples. Each pod template change can start a rollout. Preview edits with `--dry-run=server -o yaml` where supported.

```bash
kubectl set image deployment/acme acme=registry.example.org/foo:2.0.3
kubectl set env deployment/acme MY_VAR=foo
kubectl set resources deployment/acme -c acme --limits=memory=100Mi
kubectl scale deployment/acme --replicas=2
kubectl rollout restart deployment/acme
kubectl rollout status deployment/acme
kubectl rollout history deployment/acme
kubectl rollout undo deployment/acme
```

Rollback restores an earlier pod template. It does not undo manual scaling. For a temporary shell in the current namespace run `kubectl run my-shell --rm -it --restart=Never --image=ubuntu -- bash`. [kubectl reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)

## Restart deployments one at a time

When several services needed to pick up new configuration, I waited for each rollout both before and after the restart. The first wait catches a deployment already in trouble. The second stops the batch if the new pods never become ready.

This PowerShell adaptation takes an explicit list in rollout order. Check the current context and replace the example namespace and names before running it.

```powershell
$namespace = 'demo'
foreach ($name in 'api', 'worker') {
    $resource = "deployment/$name"
    kubectl -n $namespace rollout status $resource --timeout=10m
    if ($LASTEXITCODE) { throw "$name was not ready" }
    kubectl -n $namespace rollout restart $resource
    if ($LASTEXITCODE) { throw "Could not restart $name" }
    kubectl -n $namespace rollout status $resource --timeout=10m
    if ($LASTEXITCODE) { throw "$name did not recover" }
}
```
