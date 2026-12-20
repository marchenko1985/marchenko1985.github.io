# How my Ubuntu PPTP server routed client traffic

This was a 2013 `pptpd` setup. The server had tunnel address `192.168.78.1` and allocated `192.168.78.100–110` to clients. The external interface in that virtual machine was labeled `venet0:0`.

I had to configure three separate pieces. `pptpd.conf` defined the pool, the PPP configuration authenticated clients, and Linux IPv4 forwarding plus outbound masquerading let their traffic reach the external network. A successful login alone only established the tunnel.

The original setup persisted forwarding in `/etc/sysctl.conf` and restored the NAT rule from `/etc/rc.local`. Both the startup mechanism and interface name were machine-specific. PPTP is obsolete for secure remote access. I’ve omitted the credential example.
