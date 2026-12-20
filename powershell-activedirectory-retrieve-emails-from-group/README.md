# powershell activedirectory retrieve emails from group

```ps1
Get-ADGroupMember 'Sales Department' -Recursive | Get-ADUser -Properties Mail | select @{n='invite';e={ "$($_.Name) <$($_.Mail)>" }} | select -ExpandProperty invite
```
