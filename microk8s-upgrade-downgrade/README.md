# What broke during a MicroK8s upgrade from 1.18 to 1.21

We updated one node at a time, starting with `mks3`, then `mks2` and `mks1`. The first drain took about five minutes. These were the inspection and scheduling steps on the control plane.

```bash
microk8s kubectl drain mks3 --ignore-daemonsets
microk8s kubectl get pods -A -o wide
# After upgrading the target and confirming readiness
microk8s kubectl get nodes
microk8s kubectl uncordon mks3
```

The original drain also discarded local temporary data. Check what blocks eviction first. DaemonSet pods may remain. Uncordoning allows scheduling again without forcing workloads to move back.

On the target I used `sudo snap refresh microk8s --channel=1.19/stable`. On mks1 I hit `Can't connect to HTTPS URL because the SSL module is not available` and [found a related change](https://github.com/ubuntu/microk8s/pull/672/files). I skipped releases in that incident and reached 1.21. Follow the [supported upgrade sequence](https://microk8s.io/docs/upgrading) for a new cluster.

Production remained on 1.18. CronJobs broke across the version mismatch, so we returned the local nodes to 1.18 in the same order and restarted the development deployments. I did not record the failing manifest. A snap channel switch alone does not guarantee a safe control-plane downgrade.
