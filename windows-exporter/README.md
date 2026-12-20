# Correlate Windows exporter metrics with Kubernetes containers

I ran [windows_exporter](https://github.com/prometheus-community/windows_exporter) as a DaemonSet on Windows nodes. The container metrics gave me a runtime ID. To recover the pod and namespace, first find the same ID in kube-state-metrics.

```promql
kube_pod_container_info{container="my-app", container_id=~"containerd://.+"}
```

Normalize the `containerd://` prefix on both sides before joining. Inspect the actual exporter labels and check for duplicate IDs before using a PromQL many-to-one match.

The [historical manifest](kube.yml) uses host networking and a Windows HostProcess running as SYSTEM. This gives it privileged access to the node. Pin a reviewed image version, restrict access to port 9182 and check the collector names for your version. The DaemonSet and its mounted ConfigMap must share a namespace.
