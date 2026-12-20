# Separate IIS 7.5 site bindings from the HTTP.sys IP listen list

To serve one site on a specific address and port, open **Bindings** in IIS Manager and edit its HTTP binding. For example, select the local address `192.168.1.1` and enter `80` in the separate port field.

My Windows 7 notes combined the address and port in `netsh http add iplisten`. That command controls the system-wide HTTP.sys address list. It takes an IP address alone and can affect other applications.

```bat
netsh http show iplisten
```

An empty list normally allows all addresses. Adding the first entry restricts the listener, so check dependent services before changing it. The matching add and remove commands for one address are shown separately below. Use an elevated prompt only if this machine-wide change is intended.

```bat
netsh http add iplisten ipaddress=192.168.1.1
```

Remove that entry with the same address.

```bat
netsh http delete iplisten ipaddress=192.168.1.1
```

The same distinction applies to IPv6 loopback (`::1`). The original Windows 8 example removed `192.168.5.47`. Always use the address actually listed on the machine.
