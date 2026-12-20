# Register an event source and write to the Windows Application log

In Windows PowerShell register `Acme` once from an elevated prompt. Then write and query a test event.

```powershell
New-EventLog -LogName Application -Source "Acme"

Write-EventLog -LogName Application -Source "Acme" -EntryType Information -EventId 1 -Message "Hello World"

Get-EventLog -LogName Application -Source "Acme"
```

If the source already exists, check which log owns it before registering it again. These classic EventLog cmdlets target Windows PowerShell 5.1.
