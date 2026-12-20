# Prototype a WireGuard console client with short-lived peer registration

The [first experiment](../../01/kubernetes-wireguard/README.md) had a web UI for creating peer configurations. Signing out of that UI left working peers behind. I wanted the server to authorize a fresh peer for each console session.

## Proposed flow

1. The console uses device authorization with an identity provider. It generates the WireGuard key pair locally and sends only the public key to the registration API.
2. The API verifies an access token intended for that API, checks the user’s authorization and assigns a tunnel address with a short lease. UserInfo by itself does not establish permission.
3. The client configures a tunnel and the minimum routes and DNS settings it needs. The server removes the peer at logout or lease expiry. A recent handshake shows activity, not continued authorization.

## What the prototype actually did

The archived Go client used a TUN interface and the userspace WireGuard device. On macOS it searched for a free `utun` name, assigned the interface address and changed routes, Wi-Fi DNS and search domains. The Windows test needed [Wintun](https://www.wintun.net/). The identity and lease steps were design ideas. The starter code used fixed peer settings.

The old cleanup reset DNS to empty. That loses previous custom settings. Capture the initial state, restore it on error and shutdown, and account for stale configuration after a crash. Avoid sending an entire private address range into the tunnel if only one subnet is required.

[Later project](https://github.com/mac2000/wireguard)
