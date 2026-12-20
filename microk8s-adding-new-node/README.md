# Add a third node to a MicroK8s cluster

I added `mks3` to `mks1` and `mks2`. I first made sure all three names resolved on each node. On the existing cluster run `microk8s add-node`, then use its fresh join command on the new node. Keep the join token private.

```bash
# On mks3
microk8s join CONTROL_PLANE_IP:25000/JOIN_TOKEN

# On an existing node
microk8s kubectl get nodes
microk8s kubectl get pods -A -o wide --watch
```

It took about 30 seconds for the third node to appear. I subsequently rebooted the machines one at a time for updates. I waited for readiness and another five minutes between hosts. Check quorum, workload readiness and node-local data before each reboot.
