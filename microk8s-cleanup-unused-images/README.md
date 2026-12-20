# Check which images occupy a MicroK8s node

My nodes accumulated image layers after deployments. MicroK8s used containerd, so Docker cleanup did not target the relevant image store. Compare the image inventory with the containers known to the runtime on each node.

```bash
microk8s ctr images list
microk8s ctr containers list
microk8s kubectl describe node NODE_NAME
```

The original script removed any image name absent from the second column of the container listing. Tags, digests and shared layers make this an unreliable test. A deployment scaled to zero can still need the image. Check image filesystem pressure and kubelet garbage collection events first. Confirm registry access before evicting any cached image.
