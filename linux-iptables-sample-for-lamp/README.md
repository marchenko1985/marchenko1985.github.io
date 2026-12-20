# Review an IPv4 iptables policy for a LAMP server

The surprising part of my old firewall script was a rule accepting new TCP connections to ports 1024–65535. It exposed every listening service in that range, including MySQL on 3306. Replies to outbound connections were already covered by `ESTABLISHED,RELATED`.

The original host also allowed FTP, SSH, HTTP, ICMP and loopback traffic. Before reusing any of that setup, compare the listeners with the rules in their actual order.

```bash
sudo ss -lntup
sudo iptables -S
sudo iptables -L INPUT -n -v --line-numbers
sudo ip6tables -S
```

For a web host with a local database, I’d keep MySQL on a local socket or loopback, allow HTTP and HTTPS as required, and limit SSH to the management network. FTP needs separate consideration for data connections. Opening every high port isn’t necessary for ordinary outbound web requests.

My 2011 script flushed the current rules and set INPUT and FORWARD to DROP. That can disconnect a remote session or break routing. Keep console access and a rollback path when changing a policy. Ubuntu’s `iptables-persistent` was one way to retain the rules. Check whether the machine now uses nftables or another firewall manager before persisting anything.
