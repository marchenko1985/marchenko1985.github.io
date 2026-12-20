# Identify Windows file writers with Security event 4663

I wanted to see which process changed files without keeping a `FileSystemWatcher` running. Windows can record access in the Security log. Two settings have to agree. Enable successful **File System** auditing in policy and configure an auditing entry on the selected directory that applies to the intended files and children.

![Object and policy auditing, step 1](SecurityAuditing.png)

![Object and policy auditing, step 2](secpol.png)

Check `auditpol /get /subcategory:"File System"` on English Windows. A broad policy can fill the log quickly. Start with a small test folder. You need rights to read the Security log.

## Read named event fields

My first query used indexes in `ReplacementStrings`. The event XML exposes field names, so we can avoid hardcoded positions.

```powershell
$filter = @{ LogName = 'Security'; Id = 4663; StartTime = (Get-Date).AddHours(-1) }
Get-WinEvent -FilterHashtable $filter | ForEach-Object {
    $fields = @{}
    foreach ($item in ([xml]$_.ToXml()).Event.EventData.Data) {
        $fields[$item.Name] = $item.InnerText
    }
    [pscustomobject]@{
        Time = $_.TimeCreated
        Path = $fields.ObjectName
        Mask = $fields.AccessMask
        Process = $fields.ProcessName
    }
}
```

For files, `0x2` means write data, `0x4` append data and `0x10000` delete access. A mask can combine rights. `0x6` includes both write and append. A directory uses different meanings for some bits.

My proposed sync job would ignore changes by Robocopy itself to avoid a feedback loop and exclude `node_modules`. Event 4663 records use of a right. It does not resolve conflicting edits or prove a file’s final contents.
