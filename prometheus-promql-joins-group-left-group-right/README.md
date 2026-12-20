# Join Prometheus metrics with group_left and alert on slower releases

I wanted each container’s memory series to carry its pod owner. A container has a namespace and pod label, while the owner lives in `kube_pod_annotations`. There can be many containers for one pod.

```promql
container_memory_usage_bytes
  * on(namespace, pod) group_left(annotation_owner)
    max by(namespace, pod, annotation_owner) (
      kube_pod_annotations{annotation_owner!=""}
    )
```

The metadata series has value 1. Multiplication keeps the memory value and copies `annotation_owner` from the right. Enable that annotation in kube-state-metrics first. In a multi-cluster query include the cluster label in the grouping and matching keys.

## Diagnose a many-to-many error

`on(namespace, pod)` defines equality. `group_left` means the left side can have more than one series for a matching key. Use `group_right` for the mirror image. The one side must still be unique. Grouping by owner removes duplicate scrapes but cannot resolve two distinct owners. Find those cases first.

```promql
count by(namespace, pod) (
  max by(namespace, pod, annotation_owner) (
    kube_pod_annotations{annotation_owner!=""}
  )
) > 1
```

Unlike a SQL left outer join, arithmetic drops unmatched series. Use `and on(...)` for an intersection, `unless on(...)` for missing matches and `or on(...)` to retain unmatched values. For example, combine the enriched vector with `or on(namespace, pod) container_memory_usage_bytes` to retain pods without annotations.

## Alert after a rollout

A fixed latency threshold was too noisy in our cluster. All requests went through ingress, so the alternative was to compare each service with itself a day earlier and restrict the alert to recently created pods.

1. Compute a latency series per namespace and service. For a mean, divide the sum of duration rates by the sum of request rates over the same interval. Apply `offset 1d` to **both** underlying range selectors for the baseline.
2. Map pod metadata to the same service label and take `max(kube_pod_created)` per namespace and service. This is the most recent creation time in Unix seconds. Check that the mapping is unambiguous. A team owner can own multiple services.
3. With those inputs recorded as the three example series below, keep only services over 1.5 times yesterday’s latency with a pod younger than one hour.

```promql
(service:latency_now > 1.5 * service:latency_yesterday)
and on(namespace, service)
(time() - service:newest_pod_created < 3600)
```

Set the alert rule to `for: 10m`. Use filtering comparisons here. A `bool` comparison would leave zero-valued series present for the set intersection. Check traffic volume and missing baselines before relying on the result. A recent pod can also mean a restart or scale-out, so the alert indicates correlation.

![Original Prometheus query joining latency and pod age](image-20230811-102107.png)
