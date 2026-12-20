# Move a powered-off GitHub Actions runner VM between ESXi hosts

The runner needed to keep its MAC address and IP assignment. I waited for jobs to finish, powered down the guest and temporarily enabled SSH on both hosts.

![ESXi SSH and datastore settings, step 1](image-20210714-062436.png)

![ESXi SSH and datastore settings, step 2](image-20210714-062608.png)

From the destination host I copied the VM directory. The datastore browser showed the actual paths. Verify that all disks are in that directory and there is no unresolved snapshot chain. The destination below must be fresh.

```bash
scp -r admin@source.example.org:/vmfs/volumes/SOURCE/github4 /vmfs/volumes/TARGET/
```

On the destination I chose **Register an existing virtual machine** and selected the copied `.vmx` file. On first boot I chose **I moved it** because only one copy would ever run. Starting both copies would risk duplicate network and runner identities.

I disabled SSH after the transfer. Verify the network and run a test job before retiring the old copy. For disk naming see [ESXi VM files](../../../2020/01/virtual-machine-files-in-esxi/README.md).
