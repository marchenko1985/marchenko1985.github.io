# kubectl cheatsheet

https://kubernetes.io/docs/reference/kubectl/cheatsheet/

## clusters and namespaces

list clusters

```bash
kubectl config get-contexts -o=name
```

show current cluster

```bash
kubectl config current-context
```

switch cluster

```bash
kubectl config use-context my-cluster-name
```

change default namespace

```bash
kubectl config set-context --current --namespace=dev
```

## deployments

restart deployment

```bash
kubectl rollout restart deployment acme
```

rollback deployment

```bash
kubectl rollout undo deployment acme
```

update image

```bash
# kubectl set image deployment/[DEPLOYMENT_NAME] [CONTAINER_NAME]=[IMAGE]:[TAG]
kubectl set image deployment/acme acme=gcr.io/majestic-123/foo:2.0.3-master
```

change env variable

```bash
kubectl set env deployment/acme MY_VAR=foo
```

change resources

```bash
kubectl set resources deployment -l app=acme --limits memory=100Mi
```

manual scale

```bash
kubectl scale deployment foo --replicas=2
```

## other

run ubuntu

```bash
kubectl run my-shell --rm -it --image ubuntu -- bash
```
