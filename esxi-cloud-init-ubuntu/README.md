# Bootstrap an Ubuntu 20.04 cloud image on ESXi with GuestInfo

I used the [Ubuntu cloud image](https://cloud-images.ubuntu.com/focal/) VMDK to skip the installer. The download was about 500 MB and the guest saw a 10 GB virtual disk. I kept the downloaded file as a template and attached a fresh clone as the VM’s existing disk. [Video walkthrough](https://www.youtube.com/watch?v=lhWQBz5oj8o)

## Pass user data before first boot

The image needs cloud-init with VMware GuestInfo support. ESXi advanced settings take the encoded value and its encoding separately. The user data starts with **`#cloud-config`**. The earlier prose misspelled this header.

```yaml
#cloud-config
hostname: docker-demo
users:
  - default
  - name: operator
    shell: /bin/bash
    ssh_authorized_keys:
      - "REPLACE_WITH_YOUR_PUBLIC_SSH_KEY"
packages:
  - docker.io
```

Replace the public key placeholder and validate the YAML. Use `openssl base64 -A < userdata.yml` for a single line. Set `guestinfo.userdata.encoding` to `base64` and `guestinfo.userdata` to that output. Base64 is readable by anyone with access to the VM settings. Keep private keys and passwords out of it.

![ESXi GuestInfo advanced settings](esxi_advanced_userdata_cloudinit.png)

## Configure networking separately

I saw `ens160` and `ens192` on the two adapters. Check `ip link` in the guest before relying on those names. For a single DHCP adapter my metadata can be reduced to this file. It has no cloud-config header.

```yaml
instance-id: docker-demo-01
network:
  version: 2
  ethernets:
    ens160:
      dhcp4: true
```

Encode it separately into `guestinfo.metadata` and set `guestinfo.metadata.encoding` to `base64`. Give new instances distinct IDs. My lab had a roughly 500 KB field limit. Keep the bootstrap small.

## Debug a second attempt

Check `cloud-init status --long`, `/var/run/cloud-init/result.json`, `/var/log/cloud-init.log` and `/var/log/cloud-init-output.log`. Editing GuestInfo after first boot does not guarantee per-instance modules rerun. I experimented with `cloud-init single` for package, timezone and NTP modules. For a clean retry use a new clone. Resetting initialization state can also replace SSH host keys.

See [cloud-init modules](https://cloudinit.readthedocs.io/en/latest/topics/modules.html) and [automating the ESXi side](../esxi-automate-vm-creation/README.md).
