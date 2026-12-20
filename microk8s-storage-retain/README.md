# Keep MicroK8s host data after deleting a volume claim

The default hostpath class in my cluster had reclaim policy `Delete`. When I recreated a claim, Kubernetes left the original volume `Released` and provisioned a second one. The old files were still on the host. The new claim did not own them.

For this single-node test I pre-created `/data/demo/index.html` containing `Hello`. Set `Retain` on the **actual PV** and pre-bind the claim with `volumeName`. The storage class alone is insufficient for a statically created volume. My original MicroK8s version also had a [reported issue with dynamic retention](https://github.com/ubuntu/microk8s/issues/290).

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: demo
# In Microk8s when storage plugin enabled it will be only one available provisioner
provisioner: microk8s.io/hostpath
reclaimPolicy: Retain
```

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: demo
spec:
  # Here we are asking to use our custom storage class
  storageClassName: demo
  persistentVolumeReclaimPolicy: Retain
  capacity:
    storage: 100M
  accessModes:
    - ReadWriteOnce
  hostPath:
    # Should be created upfront
    path: '/data/demo'
```

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: demo
  namespace: default
spec:
  # Once again our custom storage class here
  storageClassName: demo
  accessModes:
    - ReadWriteOnce
  volumeName: demo
  resources:
    requests:
      storage: 100M
```

Apply the resources in order. Inspect `kubectl get pv demo` and `kubectl get pvc demo` for a bound claim and the intended policy. This [nginx Deployment](nginx.yaml) mounts the claim at `/usr/share/nginx/html`. Read `index.html` inside the pod to verify which volume was mounted.

When a claim is deleted, the retained PV still records the former claim identity. Stop writers, back up the directory and check the old claim UID before manually reclaiming the volume. Reusing the same claim name does not restore ownership. A direct `hostPath` mount bypasses the lifecycle entirely. Neither approach moves files between nodes or protects against disk loss.
