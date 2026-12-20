# Format the email addresses of nested Active Directory group members

Use `-Recursive` for nested groups. Filter out computers and accounts without mail addresses before formatting the invitation list.

```powershell
Get-ADGroupMember 'Sales Department' -Recursive |
    Where-Object ObjectClass -eq 'user' |
    Get-ADUser -Properties Mail |
    Where-Object Mail |
    Sort-Object Mail -Unique |
    ForEach-Object { "$($_.Name) <$($_.Mail)>" }
```

This prints a list for review. Two different accounts sharing the same address produce one entry.
