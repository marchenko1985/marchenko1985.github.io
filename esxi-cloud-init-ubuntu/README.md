# ESXi Cloud Init Bootstrap Ubuntu

How to automatically provision Ubuntu 20.04 in ESXi with help of Cloud Init

[Watch the ESXi walkthrough for Ubuntu cloud-init on YouTube](https://www.youtube.com/watch?v=lhWQBz5oj8o)

## Ubuntu Cloud Image VMDK

Ubuntu cloud images are preconfigured distributions to be run as virtual machines and to be bootstraped with cloud init

Before anything else navigate to:

https://cloud-images.ubuntu.com/

And traverse to desider ubuntu version to download its vmdk file, in my case it is here:

https://cloud-images.ubuntu.com/focal/current/

[vmdk](https://cloud-images.ubuntu.com/focal/current/focal-server-cloudimg-amd64.vmdk) which is only 500mb of size

After downloading vmdk upload it to esxi server somewhere in storage

## ESXi Virtual Machine

The next step is to create virtual machine as usual, execpt that we do not need any disks to be created, so remove them and after creating vm attach existing disk and choose uploaded vmdk file

Notes:

- in my case for experiments I am copying to to vm folder, so original vmdk can be reused many times
- note that vmdk size is 500mb, but disk will be 10gb, thats because by default cloud init has all required modules enabled so guest operating system will expand itself to take all disk space
- disk size can be changed after saving vm and reopening its settings

If you will try to boot VM it will load but you wont be able to login, because there is no users and\or passwords created, we need to configure at least this to move further

## ESXi Cloud Init GuestInfo UserData

Now the tricky part, go to virtual machine advanced settings and add two properties:

| Key                           | Value               |
| ----------------------------- | ------------------- |
| `guestinfo.userdata.encoding` | `base64`            |
| `guestinfo.userdata`          | base64 userdata.yml |

![ESXi Advanced Options - set userdata for cloud-init](esxi_advanced_userdata_cloudinit.png)

Note:

- Value is a base64 encoded cloud init file contents
- `#cloudinit` **must** be very first line for everything to work
- cloud init applied once, so if you did something wrong just start from scratch
- there is 500kb limit for this fields if your cloud init is bigger there is a way to pass base64 gzip content just google for it

Here is a starting point:

`minimal.yml`

```yaml
#cloud-config
users:
  - name: mac
    # passwd: $6$rounds=4096$4Jh2rwf9h2jM9TbQ$.CTSPJPIoIOUwKVo4A2Er19Deu945m/oD.JXVEGNH9g/piK.motblke/kpyPQ0npNKF.jZjzi61ZSBPGNbJyK/
    plain_text_passwd: secret
    groups: sudo
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
    lock_passwd: false
# guestinfo.userdata.encoding: base64
# guestinfo.userdata: I2Nsb3VkLWNvbmZpZwp1c2VyczoKICAtIG5hbWU6IG1hYwogICAgIyBwYXNzd2Q6ICQ2JHJvdW5kcz00MDk2JDRKaDJyd2Y5aDJqTTlUYlEkLkNUU1BKUElvSU9Vd0tWbzRBMkVyMTlEZXU5NDVtL29ELkpYVkVHTkg5Zy9waUsubW90YmxrZS9rcHlQUTBucE5LRi5qWmp6aTYxWlNCUEdOYkp5Sy8KICAgIHBsYWluX3RleHRfcGFzc3dkOiBzZWNyZXQKICAgIGdyb3Vwczogc3VkbwogICAgc3VkbzogQUxMPShBTEwpIE5PUEFTU1dEOkFMTAogICAgc2hlbGw6IC9iaW4vYmFzaAogICAgbG9ja19wYXNzd2Q6IGZhbHNl
```

And to grab its base64: `cat minimal.yml | base64`

Now we should be able to at least login to system

Few useful files:

```bash
# general overview
cat /var/run/cloud-init/status.json

# in my case was empty
cat /var/run/cloud-init/result.json

# stdout
cat /var/log/cloud-init-output.log

# debug
cat /var/log/cloud-init.log
```

## Second run of cloud init from withing virtual machine

https://cloudinit.readthedocs.io/en/latest/topics/debugging.html#running-single-cloud-config-modules

While we are inside VM it is a good time to configure cloud init further, there is `/etc/cloud/cloud.cfg` file, where we can append something and after that run something like:

```bash
cloud-init clean --logs

cloud-init single --name cc_ssh --frequency always
cloud-init single --name cc_package_update_upgrade_install
cloud-init single --name cc_ntp
cloud-init single --name cc_timezone
```

Here you can see that first of all you need to cleanup cloud init state, after that you can rerun concrete module.

This is how we can prepare our cloud init

In my case for demo purposes I ended up with:

[Full example `userdata.yml`](userdata.yml)

## ESXi Cloud Init Networking

To configure networking we need to do almost same steps but now with `metadata`, so add to VM following:

| Key                           | Value               |
| ----------------------------- | ------------------- |
| `guestinfo.metadata.encoding` | `base64`            |
| `guestinfo.metadata`          | base64 metadata.yml |

`metadata.yml`

```yaml
network:
  version: 2
  ethernets:
    nics:
      match:
        name: ens*
      dhcp4: false
      dhcp6: false
      addresses:
        - 192.168.106.22/24
      gateway4: 192.168.106.1
      nameservers:
        addresses: [8.8.8.8, 1.1.1.1]
# first ens160, second ens192

# guestinfo.metadata: cat metadata.yml | base64 | pbcopy
# guestinfo.metadata.encoding: base64

# guestinfo.metadata.encoding: base64
# guestinfo.metadata: bmV0d29yazoKICB2ZXJzaW9uOiAyCiAgZXRoZXJuZXRzOgogICAgbmljczoKICAgICAgbWF0Y2g6CiAgICAgICAgbmFtZTogZW5zKgogICAgICBkaGNwNDogZmFsc2UKICAgICAgZGhjcDY6IGZhbHNlCiAgICAgIGFkZHJlc3NlczoKICAgICAgICAtIDE5Mi4xNjguMTA2LjIyLzI0CiAgICAgIGdhdGV3YXk0OiAxOTIuMTY4LjEwNi4xCiAgICAgIG5hbWVzZXJ2ZXJzOgogICAgICAgIGFkZHJlc3NlczogWzguOC44LjgsIDEuMS4xLjFdCg==
```

Notes:

- there is no need for any special first line in this file
- there is same 500kb limit as for user data
- seems like first network card is always `ens160` and second `ens192`

With all this in please we should have bootstraped docker host

More info about available modules can be found here:

https://cloudinit.readthedocs.io/en/latest/topics/modules.html

And here is [how to automate esxi vm](/esxi-automate-vm-creation)
