# Scope Redis and Sentinel access to a firewalld zone

Redis listens on TCP 6379 and Sentinel on TCP 26379 by default. Define separate [firewalld services](https://firewalld.org/documentation/man-pages/firewalld.service) so a client can use one without the other.

Save these as `/etc/firewalld/services/redis.xml` and `/etc/firewalld/services/sentinel.xml` if the definitions are absent.

```xml
<?xml version="1.0" encoding="utf-8"?>
<service>
  <short>redis</short>
  <description>redis</description>
  <port protocol="tcp" port="6379"/>
</service>
```

```xml
<?xml version="1.0" encoding="utf-8"?>
<service>
  <short>sentinel</short>
  <description>sentinel</description>
  <port protocol="tcp" port="26379"/>
</service>
```

Review active zones and preserve management access before changing source assignments. This example uses a documentation subnet.

```bash
sudo firewall-cmd --get-active-zones
sudo firewall-cmd --permanent --new-zone=demo
sudo firewall-cmd --reload
sudo firewall-cmd --permanent --zone=demo --add-source=192.0.2.0/29
sudo firewall-cmd --permanent --zone=demo --add-service=redis
sudo firewall-cmd --permanent --zone=demo --add-service=sentinel
sudo firewall-cmd --check-config
sudo firewall-cmd --reload
sudo firewall-cmd --zone=demo --list-all
```

Reloading applies permanent changes and can discard runtime-only rules. Verify access before ending the management session.
