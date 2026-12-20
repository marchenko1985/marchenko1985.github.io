# Resolve local development subdomains with a wildcard BIND zone

I wanted a new project to work without editing `/etc/hosts` each time. My 2011 Ubuntu setup ran BIND on the same machine as the browser and Apache. A wildcard A record sent project names to loopback. The original examples mixed two domain suffixes, so the configuration and tests below consistently use `dev.test`.

Install `bind9` and declare the zone in `/etc/bind/named.conf.local`. Keep this development resolver accessible only to the local machine.

```text
zone "dev.test" {
    type master;
    file "/etc/bind/db.dev.test";
};
```

In `/etc/bind/db.dev.test` the wildcard covers names below the zone. The separate `@` address covers the zone itself. Increment the serial after edits.

```text
$TTL 300
@ IN SOA ns.dev.test. hostmaster.dev.test. (
  1 3600 900 604800 300
)
@  IN NS ns.dev.test.
ns IN A  127.0.0.1
@  IN A  127.0.0.1
*  IN A  127.0.0.1
```

```bash
sudo named-checkconf
sudo named-checkzone dev.test /etc/bind/db.dev.test
sudo systemctl reload bind9
nslookup test1.simple.dev.test 127.0.0.1
getent hosts test1.simple.dev.test
```

The first lookup targets BIND directly. If it returns `127.0.0.1` but `getent` fails, check the system resolver. My old DHCP client overwrote `/etc/resolv.conf`, so I used `prepend domain-name-servers 127.0.0.1;` in `/etc/dhcp3/dhclient.conf`. On newer Ubuntu installations configure the active resolver and check for a port 53 conflict first.

Next, [map the hostname to a directory in Apache](../ubuntu-configure-mass-virtual-hosting/README.md).
