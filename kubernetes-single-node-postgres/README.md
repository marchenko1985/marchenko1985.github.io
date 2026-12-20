# Run PostgreSQL 12 on Kubernetes with a persistent data subdirectory

I used the same claim name, `pg1-pvc`, locally and on GKE. The [pod and service manifest](postgres.yaml) mounts the volume at `/postgres` and initializes PostgreSQL in `/postgres/data`. An empty subdirectory avoids `initdb` complaining about filesystem entries such as `lost+found` at the mount root.

Locally I used a manual `hostPath` volume. On GKE I reserved a 10 GB SSD named `pg1` in `europe-west1-b` and bound the claim to `pg1-pv`. The old manifest used `gcePersistentDisk`. Choose an appropriate storage class and compatible zone on a current cluster.

The manifest expects a bound claim and a Secret named `pg1` with key `password` in the current namespace. `POSTGRES_USER=pg1` takes effect when initializing a fresh database. Changing the Secret later does not reset the existing database password.

```bash
kubectl get pvc pg1-pvc
kubectl apply -f postgres.yaml
kubectl wait --for=condition=Ready pod/pg1 --timeout=120s
kubectl exec -it pg1 -- psql -U pg1
```

The probes pass `pg1` explicitly because an exec probe does not run a shell to expand `$POSTGRES_USER`. The service is a regular `ClusterIP` on 5432. Other pods in the namespace can use `pg1` as the host. A headless service would specify `clusterIP: None`. PostgreSQL 12 is historical and this single pod provides no failover.
