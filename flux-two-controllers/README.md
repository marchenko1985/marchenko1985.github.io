# Following a Git commit through two Flux controllers

I wanted to understand how much had to be running for a change under `dev/app1` to reach Kubernetes. Instead of bootstrapping everything at once, I installed the two controllers separately in a test cluster and watched what each one produced.

The experiment used source-controller v1.4.1 and kustomize-controller v1.4.0. For a new cluster I'd use the [supported Flux installation](https://fluxcd.io/flux/installation/) and its matching CRDs and permissions. The part worth repeating is the pause between creating the two resources.

## First, get a revision into the cluster

Assume Flux is already installed in flux-system. Substitute a public test repository with a main branch and a dev/app1 directory. For private repositories configure authentication on the GitRepository.

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: GitRepository
metadata:
  name: demo
  namespace: flux-system
spec:
  interval: 1m
  url: https://github.com/example/demo
  ref:
    branch: main
```

Save this as source.yaml and apply it. No application is supposed to appear yet.

```bash
kubectl apply -f source.yaml
kubectl -n flux-system wait gitrepository/demo --for=condition=ready --timeout=2m
kubectl -n flux-system get gitrepository demo -o jsonpath='{.status.artifact.revision}{"\n"}{.status.artifact.url}{"\n"}'
```

The source controller resolves the branch, fetches the repository and makes an artifact available inside the cluster. The revision tells me which commit it fetched. The URL explains why the original manual installation included a Service for the source controller. A second controller needs to retrieve the archive.

## Then, apply one path from that revision

```yaml
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: app1
  namespace: flux-system
spec:
  interval: 5m
  sourceRef:
    kind: GitRepository
    name: demo
  path: ./dev/app1
  prune: true
```

Save this as app.yaml. Use only a trusted repository and an isolated test namespace for the workload manifests. With pruning enabled, removing an object from the desired set can remove it from the cluster. Restrict the reconciler's permissions before allowing other people to write to the source.

```bash
kubectl apply -f app.yaml
kubectl -n flux-system get kustomization app1 -o jsonpath='{.status.lastAppliedRevision}{"\n"}'
kubectl -n flux-system describe kustomization app1
```

The Flux Kustomization is a live resource watched by the controller. A kustomization.yaml inside dev/app1 is a build recipe in the repository. They have similar names and different jobs. Several Flux Kustomizations can consume different paths in the same source artifact.

## What I check when a change doesn't show up

* If the artifact revision is old, inspect the GitRepository conditions, credentials and branch. Changing the workload manifest won't fix a failed fetch.
* If the artifact is current but lastAppliedRevision is old, inspect the Kustomization conditions. Check artifact access, the path, build errors and permission to apply the objects.
* If both revisions match, check the rendered workload and pod rollout. A successful apply by itself doesn't establish application health. Add explicit health checks or wait behavior where needed.

The one-minute and five-minute intervals aren't two timers that must both expire in sequence. A new artifact can trigger reconciliation immediately. The periodic reconciliation is also useful when somebody edits an object directly in the cluster without changing Git.
