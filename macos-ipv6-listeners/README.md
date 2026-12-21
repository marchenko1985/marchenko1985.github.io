# Find IPv6 addresses and listening TCP services on macOS

I was checking which address to use for a Mac mini behind a UniFi Dream Router 7. There were two separate questions. Which address is likely to survive the next temporary address rotation? Which processes accept connections on it?

```bash
networksetup -listallhardwareports
ifconfig en0 | grep 'inet6'
ifconfig en0 | grep 'inet6.*autoconf secured'
```

Replace `en0` with the active interface. On my setup the last command picked out the auto-configured address marked `secured`. Prefer a non-temporary address over one marked `temporary` for a service. The network prefix can still change, so treat this as a snapshot. If the filter returns nothing, read the unfiltered list.

```bash
lsof -nP -i6TCP -sTCP:LISTEN
```

Read the local endpoint in the NAME column. `[::1]` is loopback. A link-local address is confined to its link. An IPv6 wildcard listener (`*:port` on an IPv6 row) can accept connections on multiple local addresses. Run with elevated privileges if you need visibility into other users’ processes.

My original filter discarded lines containing `::1` or `fe80` and called the remainder globally reachable. That was too strong. A substring match can also discard an unrelated address like `2001:db8::123`. Even a global address with a listening socket tells you nothing conclusive about the router’s inbound policy or the Mac’s firewall. Check those separately before drawing conclusions about reachability.
