# Preview a change to the current domain user’s office phone

In the Active Directory PowerShell module resolve the Windows identity by SID. This avoids hard-coding the username.

```powershell
$sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
$user = Get-ADUser -Identity $sid -Properties OfficePhone
$user | Select-Object SamAccountName, OfficePhone
Set-ADUser -Identity $user -OfficePhone '+1 202 555 0100' -WhatIf
```

Check the selected account, substitute the intended number and omit `-WhatIf` when ready. Read `OfficePhone` again to confirm. A directory policy may restrict self-service updates.
