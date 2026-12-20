# Compare HAProxy round robin for HTTP with least connections for Memcached

I provisioned two web VMs and an HAProxy VM with Vagrant. Each Apache site returned a hostname so I could tell which backend answered. The HTTP setup used the following routing pattern with health checks.

```text
frontend www
    bind :80
    mode http
    default_backend nodes

backend nodes
    mode http
    balance roundrobin
    server web1 web1:80 check
    server web2 web2:80 check
```

A few refreshes in the browser kept showing the same backend. I used multiple requests with ApacheBench and checked backend counters on the lab stats page at `ha:1936`. Keep that page private.

## The Memcached variant

I tried two more VMs and later two Docker containers. The container setup passed addresses through legacy Docker link variables. The key change was switching to TCP mode and balancing connections.

```text
listen memcached
    bind 127.0.0.1:11211
    mode tcp
    balance leastconn
    server mem1 mem1:11211 check
    server mem2 mem2:11211 check
```

These snippets assume the names resolve and timeouts are configured in the defaults. `leastconn` chooses a server for a connection without inspecting cache keys. A write followed by a read on another connection may miss. Use client-side key distribution when the cache needs stable key placement.
