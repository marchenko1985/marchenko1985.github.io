# Diagnose “failed to allocate a serviceIP: range is full” in MicroK8s

Octopus could no longer create Services. I initially suspected MetalLB because we had almost 200 LoadBalancer Services. Counting all Service rows gave 254. That included the heading and did not account for headless Services. Count assigned cluster IPs instead.

```bash
microk8s kubectl get services -A -o json |
  jq '[.items[] | (.spec.clusterIPs // [.spec.clusterIP])[] |
       select(. != null and . != "None")] | unique | length'
grep -- --service-cluster-ip-range /var/snap/microk8s/current/args/kube-apiserver
```

The exhausted pool was the Kubernetes Service CIDR. LoadBalancer Services normally consume a ClusterIP as well as an external address. Adding MetalLB addresses would leave the internal pool unchanged.

Following [MicroK8s issue 1917](https://github.com/ubuntu/microk8s/issues/1917), I changed the API server range from a /24 to a /16 on that installation. This is historical context. A live CIDR change needs a version-specific migration plan, consistent control-plane settings and checks for overlap with the pod and host networks.
