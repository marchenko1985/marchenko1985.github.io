# Configure DHCP and two static IPv4 addresses with Ubuntu ifupdown

These settings are for an older Ubuntu installation where `ifupdown` managed `eth0`. Check which interface and network manager are active before applying them. A Netplan or NetworkManager setup uses different configuration.

http://www.ubuntugeek.com/ubuntu-networking-configuration-using-command-line.html

The examples below use the interfaces file. Choose DHCP or static configuration for the primary address.

```
/etc/network/interfaces
```

DHCP

```
auto eth0
iface eth0 inet dhcp
```

Static

```
auto eth0
iface eth0 inet static
address 192.168.7.101
gateway 192.168.7.1
netmask 255.255.255.0
network 192.168.7.0
broadcast 192.168.7.255
```

## Add a second static address

Keep the default gateway on the primary interface. The alias only needs its additional address and subnet.

```
auto eth0:1
iface eth0:1 inet static
address 192.168.7.102
netmask 255.255.255.0
network 192.168.7.0
broadcast 192.168.7.255
```

## Apply changes from a local console

Restarting networking can disconnect an SSH session.

```
sudo /etc/init.d/networking restart
```

## Change the running hostname until reboot

```
sudo /bin/hostname newname
```

## DNS

A resolver manager may regenerate this file.
```
sudo nano /etc/resolv.conf
```

Example resolver configuration

```
search example.com
nameserver 192.168.7.1
```
