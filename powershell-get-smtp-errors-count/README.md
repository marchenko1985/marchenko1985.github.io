# Count SMTP service errors by day in the Windows System log

My original pipeline counted every `smtpsvc` event, including warnings and informational entries. Add `-EntryType Error` for errors only. Group on the date value before formatting to avoid splitting a localized date string.

```powershell
Get-EventLog -LogName System -Source smtpsvc -EntryType Error |
    Group-Object { $_.TimeGenerated.Date } |
    Sort-Object { $_.Group[0].TimeGenerated.Date } -Descending |
    Select-Object @{Name='Date'; Expression={$_.Group[0].TimeGenerated.Date}}, Count
```

The earlier unfiltered Windows PowerShell run produced these totals. The saved output cannot tell us how many were errors.

```text
Date       Count
----       -----
03.04.2014 35349
02.04.2014 17685
```
