# Mount an NFS export temporarily on Ubuntu

Install the client tools and use an empty mount point. Substitute the server and export path.

```bash
sudo apt-get install nfs-common
sudo mkdir -p /mnt/nfs
showmount -e files.example.org
sudo mount -t nfs files.example.org:/nfs /mnt/nfs
findmnt /mnt/nfs
sudo umount /mnt/nfs
```

The command is `umount`. An NFSv4-only server may accept the mount even when `showmount` cannot enumerate exports.
