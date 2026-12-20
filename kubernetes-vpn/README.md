# Resolve Kubernetes Service names over a VPN on macOS

Once the VPN connected, I could use full Service names without running a separate `kubectl port-forward` for each application. Short names still failed. Setting the search suffix on the VPN service did nothing on my Mac. Setting it on Wi-Fi worked.

Test the full name first and check which resolvers macOS selected.

```bash
scutil --dns
dns-sd -q myapp.mynamespace.svc.cluster.local
```

Stop the query with Ctrl-C. Record the current search domains before trying the workaround. `-setsearchdomains` replaces the list, so preserve any existing entries and restore them when finished.

```bash
networksetup -getsearchdomains Wi-Fi
networksetup -setsearchdomains Wi-Fi mynamespace.svc.cluster.local
dns-sd -q myapp
```

The old lab used a privileged IPsec/L2TP container and UDP 500 and 4500. `VPN_DNS_SRV1` pointed to CoreDNS. The original suggestion to make `VPN_L2TP_NET` overlap the pod CIDR risks routing conflicts. Use a separate client pool, explicit routes and a return path to permitted destinations. DNS resolution alone cannot make an unrouted ClusterIP reachable.

Prefer split DNS scoped to the VPN when available. The [internal ingress rewrite](../../11/kubernetes-coredns-wildcard-ingress/README.md) was optional for application hostnames.
