# Rejoin a MicroK8s node after a cluster outage

After the outage I rebuilt membership one machine at a time. These steps assumed `mks1` still had a working control plane. If quorum is lost, recover the datastore before attempting normal membership changes.

1. On `mks3` I used `microk8s leave`.
2. On `mks1` I removed the departed member with `microk8s remove-node mks3`.
3. I ran `microk8s reset` on the detached node. This was a destructive reset to defaults. Preserve required configuration and local workload data before considering it.
4. On `mks1` I generated a new join command with `microk8s add-node` and used it on `mks3`.
5. I checked `microk8s kubectl get nodes` and pod readiness before touching the next member.

I found all add-ons enabled on `mks3`. I suspected a connection to the failure but never verified it. See [adding the third node](../../04/microk8s-adding-new-node/README.md) for the original join checks.
