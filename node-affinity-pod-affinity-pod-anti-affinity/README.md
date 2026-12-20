# Choose node affinity, pod affinity or anti-affinity in Kubernetes

I wanted the dictionary service on application nodes, Redis near a dictionary pod and multiple copies of the same service on different machines. Each rule answers a different scheduling question.

| What should the scheduler inspect? | Rule | Example |
| --- | --- | --- |
| Labels on the node | Node affinity | [Select the app pool](nodes.yaml) by `poolDestination=app` |
| Nearby pods with matching labels | Pod affinity | [Prefer the same host](together.yaml) for related pods |
| Nearby pods to avoid | Pod anti-affinity | [Spread replicas](apart.yaml) over hosts |

`topologyKey: kubernetes.io/hostname` treats each host as a domain. Using a zone label instead changes “nearby” to “in the same zone.” The pod selector matches labels in the specified namespaces, defaulting to the incoming pod’s namespace.

In the [combined example](combined.yaml) I wanted three nginx replicas on different hosts and Redis on one of those hosts. Apply it in a disposable namespace and inspect `kubectl get pods -o wide`. The preferred rules influence scoring only. A required anti-affinity rule would leave a fourth replica pending on a three-node cluster. Required affinity needs a suitable domain with a matching pod. It does not require a single pod to be on every matching host.

`IgnoredDuringExecution` means a later label change alone does not evict a running pod. For a numerical distribution across nodes, see [topology spread constraints](../../../2021/11/kubernetes-spread-pods-across-nodes/README.md).
