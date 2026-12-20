# Use the APT mirror transport on Ubuntu Trusty

I used the mirror list transport to pick an archive without hard-coding a regional host during provisioning. These are historical one-line entries for Ubuntu 14.04.

```text
deb mirror://mirrors.ubuntu.com/mirrors.txt trusty main restricted universe multiverse
deb mirror://mirrors.ubuntu.com/mirrors.txt trusty-updates main restricted universe multiverse
deb mirror://mirrors.ubuntu.com/mirrors.txt trusty-backports main restricted universe multiverse
deb mirror://mirrors.ubuntu.com/mirrors.txt trusty-security main restricted universe multiverse
```

Trusty has left standard support. Check the installed release and supported archive endpoints before changing sources. Keep the distribution’s security source and verify the selected origins with `apt-cache policy`. Mirror selection alone does not guarantee the fastest download.
