# Mount an SMB share on Ubuntu using a protected credentials file

Install `cifs-utils` and create an empty mount point at `/mnt/desktop`. Use `sudoedit` to put `username=`, `password=` and, if required, `domain=` on separate lines in a root-owned `/root/.smbcredentials` with mode 0600. Keep the password out of the command line and `/etc/fstab`. For a persistent mount add one line to `/etc/fstab`.

```text
//files.example.org/desktop /mnt/desktop cifs credentials=/root/.smbcredentials,uid=1000,iocharset=utf8,_netdev,nofail 0 0
```

Replace 1000 with the local user ID from `id -u`. Use `sudo mount /mnt/desktop` to test this entry and `sudo umount /mnt/desktop` to detach. The old configuration forced legacy NTLM and mounted drive-wide administrative shares. Let the client negotiate with the server and limit access to the required share.
