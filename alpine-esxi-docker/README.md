# Use the Alpine Virtual ISO for a small Docker host on ESXi

I was looking for a replacement for RancherOS. The [Alpine Virtual ISO](https://alpinelinux.org/downloads/) was about 55 MB in 2021. That was the installer size. I did not measure the installed footprint against Ubuntu.

In ESXi I selected **Other 5.x or later Linux (64-bit)** and BIOS boot.

![ESXi guest OS selection](guest.png)

![BIOS boot setting](bios.png)

I booted the ISO, ran `setup-alpine`, chose OpenSSH and installed to the disposable VM disk in `sys` mode. After rebooting from disk, I enabled the community repository matching the installed Alpine release in `/etc/apk/repositories`.

```bash
apk update
apk add open-vm-tools docker
rc-update add open-vm-tools default
rc-service open-vm-tools start
rc-update add docker default
rc-service docker start
docker info
```

![ESXi recognizes open-vm-tools](vmtools.png)

Use a separate account and SSH keys for remote administration. Access to the Docker daemon effectively grants root privileges. Update packages within the configured release with `apk update` and `apk upgrade`.

## Growing the guest disk

After increasing the virtual disk, I used `cfdisk` to extend the last partition into adjacent free space. Back up before editing the partition table and preserve its starting sector.

![Partition layout before extending the filesystem](cfdisk.png)

In my VM the ext4 filesystem was on `/dev/sda3`. Once the kernel saw the new partition size, I installed `e2fsprogs-extra`, ran `resize2fs /dev/sda3` and checked `df -h /`. The [single-partition installation without swap](https://wiki.alpinelinux.org/wiki/Setting_up_disks_manually) remained an idea. I did not verify it.
