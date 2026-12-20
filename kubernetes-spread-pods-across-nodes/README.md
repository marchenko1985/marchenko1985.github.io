# Spread Deployment replicas across Kubernetes nodes

With three nodes I wanted ten nginx pods distributed as evenly as capacity allowed. Match the topology selector to the pod template labels and count by hostname. Save this Deployment as `deployment.yaml`.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: demo
  labels:
    app: demo
spec:
  replicas: 1
  selector:
    matchLabels:
      app: demo
  template:
    metadata:
      labels:
        app: demo
    spec:
      # ask Kubernetes to spread pods across nodes
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: ScheduleAnyway
          labelSelector:
            matchLabels:
              app: demo

      containers:
        - name: nginx
          image: nginx:alpine
```

Apply it, then run `kubectl scale deployment demo --replicas=10` and inspect `kubectl get pods -l app=demo -o wide`. A 4/3/3 split has skew one. `ScheduleAnyway` is a preference. If two nodes lack resources the third can still receive more pods. Use `DoNotSchedule` for a hard constraint and check eligible domains and `minDomains` support if the number of distinct nodes matters. Scheduling rules do not automatically relocate existing pods.
