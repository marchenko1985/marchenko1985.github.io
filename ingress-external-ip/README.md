# Route Kubernetes Ingress to an external HTTP server

The backend was outside the cluster. I created a Service without a selector and a matching Endpoints object by hand. The Ingress still references a Service port. The controller must be able to reach the external address.

```mermaid
flowchart LR
    Request --> ingress
    subgraph Kubernetes
        ingress[Ingress] --> service[Service] --> endpoint[Endpoint]
    end
    endpoint --> ip[External IP]
```

In the [2022 manifest](kube.yml) replace the documentation IP, host and ingress class. For new clusters use a managed-by-you EndpointSlice with the `kubernetes.io/service-name` label matching the Service. The older Endpoints API is deprecated. An ExternalName Service is a DNS alternative where the controller supports it. Verify the backend Host header and TLS name.

```bash
curl --resolve "app.example.org:80:$INGRESS_IP" http://app.example.org/login.aspx
```

Set `INGRESS_IP` to the controller address. Using the backend IP here would bypass the route you want to test.
