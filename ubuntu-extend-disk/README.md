# Grow an Ubuntu VM disk with and without LVM

I increased two virtual disks from 32 to 64 GB. The hypervisor showed the larger disks but `lsblk` still reported 32 GB until I asked the guest to rescan the SCSI disk.

```bash
echo 1 | sudo tee /sys/class/block/sda/device/rescan
```

Check `lsblk -f`, `findmnt /` and the partition layout. The examples assume a backup, a disk named `sda`, an ext4 filesystem and free space directly after the partition. Install `cloud-guest-utils` for `growpart`. Choose only the path matching the guest.

## Plain ext4 on partition 2

```bash
sudo growpart /dev/sda 2
sudo resize2fs /dev/sda2
```

## LVM physical volume on partition 3

```bash
sudo growpart /dev/sda 3
sudo pvresize /dev/sda3
sudo lvdisplay
sudo lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
```

`pvresize` makes the newly available space visible to LVM. `-r` grows the filesystem with the logical volume. `+100%FREE` consumes all free extents in the volume group, including any previously unused capacity. Use an explicit increment to keep space for other volumes. Verify both cases with `df -h /`.
