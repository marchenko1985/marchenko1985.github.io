# Create and register an ESXi VM from the host shell

I started with [esxi-vm-create](https://github.com/josenk/esxi-vm-create/blob/master/esxi-vm-create) and removed VMX properties until I could see which ones mattered. ESXi regenerated values such as `uuid.bios` and `uuid.location`. The small VM below registered and booted on my host with virtual hardware version 19.

```ini
.encoding = "UTF-8"
config.version = "8"
displayName = "test1"
guestOS = "ubuntu-64"
memSize = "1024"
virtualHW.version = "19"

ide0:0.fileName = "system.vmdk"
ide0:0.present = "TRUE"
```

The VMX is configuration. The VMDK supplies the disk. My later script cloned the Ubuntu cloud disk into a new folder using thin provisioning and expanded the **copy** to 20 GB.

```bash
dir=/vmfs/volumes/storage/test
mkdir "$dir" &&
  vmkfstools -i /vmfs/volumes/storage/iso/system.vmdk -d thin "$dir/test.vmdk" &&
  vmkfstools -X 20G "$dir/test.vmdk"
```

For that clone change the VMX disk filename to `test.vmdk` and save the file as `test.vmx` in the new directory. The minimal example has no network adapter. In the fuller VM I used a SCSI disk at `scsi0:0.fileName`, configured the controller and set each `ethernetX.networkName` to an existing port group. I omitted `ethernet1.*` on single-NIC guests. Keep the display name, NVRAM path and guest hostname distinct for each clone.

```bash
vim-cmd solo/registervm /vmfs/volumes/storage/test/test.vmx
vim-cmd vmsvc/getallvms
```

Use the returned ID with `vim-cmd vmsvc/power.on ID`. The example IDs from other hosts are meaningless here. For a clean shutdown with guest tools use `vim-cmd vmsvc/power.shutdown ID`.

For [cloud-init](../esxi-cloud-init-ubuntu/README.md) I needed single-line Base64 in `guestinfo.userdata`. My ESXi shell lacked `base64` and `tr`. I used `openssl base64 -A < userdata.yml`. YAML indentation caused most of my failed boots, so validate the source before encoding it.
