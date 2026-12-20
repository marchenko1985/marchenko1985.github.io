# Check Elasticsearch data persistence on single-node Kubernetes

I ran Elasticsearch and Kibana 7.5.0 locally and on GKE. I wanted to change the storage backing without editing the pod. Both setups named the volume `es1-pv` and the claim `es1-pvc`. The pod only needed the claim name.

- Locally the volume used `hostPath` and the manual storage class. The directory belongs to the node, so a different node can see an empty directory.
- On GKE I reserved a 10 GB SSD named `es1` in `europe-west1-b`. The historical `gcePersistentDisk` volume referenced its name and used an empty storage class. Keep the node in the disk’s zone and request no more than its capacity. For a new cluster use the provider’s CSI driver.

The relevant parts of the original pod were as follows.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: es1
spec:
  volumes:
    - name: data
      persistentVolumeClaim:
        claimName: es1-pvc
  containers:
    - name: es1
      image: docker.elastic.co/elasticsearch/elasticsearch:7.5.0
      env:
        - name: discovery.type
          value: single-node
        - name: xpack.security.enabled
          value: "true"
        - name: ELASTIC_PASSWORD
          valueFrom:
            secretKeyRef:
              name: es1
              key: password
      volumeMounts:
        - name: data
          mountPath: /usr/share/elasticsearch/data
```

The claim must be bound and writable by the Elasticsearch process. My setup used group 1000 and `vm.max_map_count=262144` on the node. I also ran an exporter on 9114 and Kibana on 5601. TLS and OIDC were unfinished. Keep this historical setup isolated.

## What survives a restart?

I wrote a test document through the local API on 9200 and read it back. In an authenticated console use the same ID for both requests.

```http
PUT /test/_doc/1
{"foo":"bar"}

GET /test/_doc/1
```

I originally stopped PID 1 and repeated the read. That checks a container restart. To test the claim, recreate the disposable pod while retaining the PVC, wait for readiness and read the same ID again. Check `kubectl get pv` and `kubectl get pvc` before cleanup. Deleting the claim can delete the underlying disk depending on reclaim policy.
