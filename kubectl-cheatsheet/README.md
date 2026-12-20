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
