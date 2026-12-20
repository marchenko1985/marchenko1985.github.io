# Separate kubectl client authentication from Kubernetes RBAC

I wanted to see what a newly issued identity could do before granting a role. Kubernetes accepted the client certificate and used its subject CN as the username. Authorization remained a separate step. There is no ordinary User object to create.

For this lab the client generated a private key locally and sent only the CSR to the cluster administrator. The administrator reviewed the requested identity and groups, signer `kubernetes.io/kube-apiserver-client`, lifetime and `client auth` usage before approval. Approval and issuance are separate conditions. The signer must be configured and trusted by the API server.

Build a separate kubeconfig with the server URL, trusted CA, client certificate and matching private key. Protect it like a credential. Check access with that file explicitly.

```bash
kubectl --kubeconfig ./demo.conf auth whoami
kubectl --kubeconfig ./demo.conf auth can-i get pods -n demo
```

For a read-only test an administrator can bind the built-in view role in one disposable namespace. Use the exact CN in place of `demo-reader`.

```bash
kubectl -n demo create rolebinding demo-reader --clusterrole=view --user=demo-reader
kubectl --kubeconfig ./demo.conf auth can-i get pods -n demo
kubectl --kubeconfig ./demo.conf auth can-i delete pods -n demo
```

With no other grants, expect yes and no respectively. Remove the test binding afterward. Deleting a CSR does not invalidate an issued certificate. For people, prefer short-lived identity provider sessions and group-based RBAC.
