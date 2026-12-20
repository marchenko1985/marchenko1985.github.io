# Mount NFS share to Ubuntu Server

```bash
sudo apt-get update
sudo apt-get install -y nfs-common
sudo mkdir -p /mnt/nfs
```

## Mount temporarily

```bash
sudo mount.nfs mac.rabota.local:/nfs /mnt/nfs
```

## List mounts

```bash
df -H
```

## Unmount

notice that command is unmount without N letter

```bash
sudo umount /mnt/nfs
```

## List available shares on remote machine

```bash
showmount -e mac.rabota.local
```
