# Read the Fail2ban counters for the SSH jail

After installing `fail2ban` on Ubuntu, I checked which jails actually ran. The first command listed only `sshd`. The second gave the filter and action counters for that jail.

```bash
sudo fail2ban-client status
sudo fail2ban-client status sshd
```

After a few hours the jail watching `/var/log/auth.log` showed **194 total failures** and **15 total bans**, but only one current failure and zero active bans. Expired bans disappear from the current list. Totals count events, so 15 bans need not mean 15 different addresses. Check the configured log source and jail status on the installed distribution.
