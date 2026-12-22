# Moving an AKS application pool to ephemeral OS disks

Azure Advisor suggested ephemeral OS disks. I copied the Terraform definition for our application pool, changed its name from `app003` to `app004`, added `os_disk_type = "Ephemeral"` and ran apply. That was as far as the June 2023 migration got.

> The Virtual Machine size Standard_D8s_v5 does not support Ephemeral OS disk

The old pool worked with that size because its OS disk was managed separately. An ephemeral OS disk lives on the VM's local storage. Having enough CPU and memory for the pods says nothing about whether the VM can host the OS image. This is a node OS choice, separate from a pod's `ephemeral-storage` request or a persistent volume.

## What I would check before repeating the experiment

Start with the actual pool and the SKU in the cluster's region. These are read-only checks.

```bash
az aks nodepool show -g demo --cluster-name demo-aks -n app003 \
  --query '{size:vmSize,disk:osDiskSizeGb,type:osDiskType,labels:nodeLabels,taints:nodeTaints,zones:availabilityZones}'

az vm list-skus --location westeurope --resource-type virtualMachines \
  --size Standard_D8s_v5 --all \
  --query "[?name=='Standard_D8s_v5'].{restrictions:restrictions,capabilities:capabilities[?name=='EphemeralOSDiskSupported' || name=='CachedDiskBytes' || name=='MaxResourceVolumeMB']}"
```

Check the [placement options and capacity requirements](https://learn.microsoft.com/en-us/azure/virtual-machines/ephemeral-os-disks) for the exact SKU. An affirmative capability flag alone doesn't establish that the requested OS disk fits. Verify the image and disk size with a small new pool before moving workloads. The error above records what happened then, not a current SKU inventory.

The original pool autoscaled from 1 to 30 nodes, allowed 200 pods per node and labeled them `poolDestination=app`. Keep the scheduling contract when changing the pool name. A pod pinned to the old pool by name won't follow that shared label. Check subnet addresses, regional quota and capacity for both pools during the overlap. Inspect the Terraform plan for an addition with the old pool still present.

## Three plans, depending on the cost of interruption

| Environment | Proposed move | Main trade-off |
|---|---|---|
| Production | Bring up a second pool, cordon an old node, move workloads deliberately, then drain it. Repeat. | Previous careful migrations took roughly four hours. |
| Test | Bring up the second pool and drain old nodes one at a time without separately restarting each deployment. | Autoscaling and cold pulls of hundreds of images could dominate recovery. |
| Disposable development | Allow Terraform to replace the only application pool during a maintenance window. | Expect downtime if there is nowhere else to schedule the pods. |

The four hours came from earlier work. I never measured these three approaches against each other on the failed migration.

For the careful move I would start with one node and inspect what would be displaced.

```bash
kubectl get nodes -L agentpool,poolDestination
kubectl get pods -A --field-selector spec.nodeName="$NODE" -o wide
kubectl get pdb -A
```

The original idea was to restart each affected Deployment and wait for its rollout before draining. A restart affects **every replica of that Deployment**, including replicas on other nodes. Deduplicate controllers and avoid restarting the same application for every node. Cordoning one node also leaves other old nodes eligible. Check where the replacement pods actually land.

Before proceeding, verify readiness and real traffic, check disruption budgets and identify local data that a drain would discard. A rollout follows the Deployment's surge and availability settings. A disruption budget constrains voluntary evictions separately. Neither guarantees uninterrupted service for a single replica.

Keep the old pool until the replacements are healthy. If the first move stalls, stop and uncordon the old node while investigating. I scoped this to the application pool. The ingress and system workloads needed their own migration plan.
