# Restore an IIS applicationHost.config backup with AppCmd

After an Octopus deployment the machine-wide IIS configuration was malformed. I recovered it from configuration history. First save a copy of the current configuration for diagnosis and list the available backups in an elevated CMD session.

```bat
cd /d %windir%\System32\inetsrv
appcmd list backup
```

My selected entry was `CFGHISTORY_000001448`. Check the timestamp and contents on your server before running `appcmd restore backup "CFGHISTORY_000001448"`. Restoration affects all sites and can interrupt service. Check `appcmd list site`, application pools and the affected endpoints afterward.
