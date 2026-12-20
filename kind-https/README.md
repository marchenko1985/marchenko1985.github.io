# Test HTTPS Ingress locally with kind and a development certificate

I wanted the host browser and applications inside a pod to use the same HTTPS name. The host browser went to loopback. A pod needed the ingress controller Service instead. The 2024 setup mapped the host ports to a labeled node. This revision binds them to loopback.

```bash
cat <<EOF | kind create cluster --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: InitConfiguration
    nodeRegistration:
      kubeletExtraArgs:
        node-labels: "ingress-ready=true"
  extraPortMappings:
  - containerPort: 80
    hostPort: 80
    listenAddress: "127.0.0.1"
    protocol: TCP
  - containerPort: 443
    hostPort: 443
    listenAddress: "127.0.0.1"
    protocol: TCP
EOF
kubectl wait --for=condition=Ready node --all --timeout=90s
```

I used ingress-nginx in 2024. For a new setup follow the [current kind instructions](https://kind.sigs.k8s.io/docs/user/ingress/) and match the class and port mappings to the controller. Wait for its readiness separately.

Use a local certificate whose SAN includes `demo.localhost.direct`. Keep the key private. The old experiment used shared wildcard material. Create the TLS Secret in the same namespace as the [demo manifests](demo.yml). Set `ingressClassName` if there is no default.

```bash
kubectl create secret tls tls --cert=server.pem --key=server.key
kubectl apply -f demo.yml
kubectl rollout status deployment/demo
curl --cacert ca.pem --resolve demo.localhost.direct:443:127.0.0.1 https://demo.localhost.direct/
```

Inside the cluster I used a CoreDNS template to return a CNAME for the controller Service. A fixed A record breaks if the ClusterIP changes. Keep the original hostname for SNI and check the trust store in the container. See the [CoreDNS experiment](../../../2022/11/kubernetes-coredns-wildcard-ingress/README.md). Verify `kind get clusters` before deleting the disposable cluster by name.
