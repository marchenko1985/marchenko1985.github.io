# Add an AKS node pool label without dropping existing labels

Our admission webhook required a node selector on every Deployment. The Windows pool I created for a legacy application lacked the custom label that selector expected. I updated the pool so replacement nodes would inherit it.

```bash
az account show --query name -o tsv
az aks nodepool show -g "$RESOURCE_GROUP" --cluster-name "$CLUSTER_NAME" \
  -n "$POOL_NAME" --query nodeLabels
# Example for a pool with no other custom labels
az aks nodepool update -g "$RESOURCE_GROUP" --cluster-name "$CLUSTER_NAME" \
  -n "$POOL_NAME" --labels poolDestination=windows
kubectl get nodes -L poolDestination,kubernetes.io/os
```

The update replaces the custom label set. Include any existing labels you need to retain. Verify both the Azure subscription and the kubectl context. I saw a quick update with no visible downtime on that pool. Check scheduling constraints before changing labels on a busy pool.
