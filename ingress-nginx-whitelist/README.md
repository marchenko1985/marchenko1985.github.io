# Limit ingress-nginx requests to a source CIDR

This annotation belonged to the community ingress-nginx controller. Other controllers can ignore it. In this fragment replace the documentation address with the permitted client’s actual egress IP.

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/whitelist-source-range: "192.0.2.15/32"
spec:
  ingressClassName: nginx
```

A /32 allows one IPv4 address. Use comma-separated CIDRs for several networks. Check which address the controller sees after any load balancer or reverse proxy. Accept forwarded headers only from trusted proxies. Test from both sides of the boundary before relying on the policy. [Original annotation reference](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/#whitelist-source-range)
