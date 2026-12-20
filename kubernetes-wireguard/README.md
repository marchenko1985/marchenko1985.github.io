# What WireGuard needed to reach Kubernetes Services on AKS

I wanted a developer machine to resolve Service names and reach internal workloads without opening a port-forward for each one. In the AKS experiment, the LinuxServer WireGuard pod used UDP 51820 behind a LoadBalancer. The client endpoint had to point at the public load balancer address.

Three independent pieces mattered.

- The kernel already provided WireGuard. Creating the interface needed `NET_ADMIN`. I did not need full privileged mode, a module mount or extra sysctls on those nodes.
- The tunnel used its own subnet. Limit `AllowedIPs` to required ranges and check the return route. The lab used masquerading, which changes the source IP visible to applications.
- DNS had to reach CoreDNS over the tunnel. Check a fully qualified Service name before adding search domains. A handshake alone proves neither DNS nor application routing.

The [Go experiment](wireguard/wireguard.go) lists and removes peers and chooses an unused address. Concurrent registrations need coordinated allocation. I also tried a shell-based FastCGI interface. It handled peer configurations containing private material, so I left the UI screenshots and deployment out of the public walkthrough. Prefer client-generated private keys and register only public keys.

[Project dependencies](dependencies.txt) · [Console client follow-up](../../02/golang-wireguard-console-client/README.md) · [Later implementation](https://github.com/mac2000/wireguard)
