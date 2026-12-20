# Join Ubuntu to Active Directory with PBIS Open

This machine used PowerBroker Identity Services Open. The original package repository and global `apt-key` setup are obsolete. These commands record the steps after installation. Verify domain DNS and time synchronization first.

```bash
sudo /opt/pbis/bin/domainjoin-cli join example.org join-user
sudo /opt/pbis/bin/config UserDomainPrefix EXAMPLE
sudo /opt/pbis/bin/config AssumeDefaultDomain true
sudo /opt/pbis/bin/config LoginShellTemplate /bin/bash
sudo /opt/pbis/bin/update-dns
sudo /opt/pbis/bin/find-user-by-name exampleuser
```

Enter the join credentials at the prompt. The default domain allowed short login names. I saw lowercase names and could only sign in after a delay and another reboot. I never isolated which mattered. Check directory lookup separately from interactive login.
