# IIS recover malformed application host config

in our case Octopus Deploy managed to somehow broke machine level IIS host config, thankfully it can be restored like so

```bash
cd c:\Windows\system32\inetsrv
appcmd list backup
appcmd restore backup CFGHISTORY_000001448
```
