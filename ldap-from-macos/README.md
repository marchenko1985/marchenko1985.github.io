# Check your Active Directory identity from macOS with LDAP

With OpenLDAP client tools and a trusted directory certificate, prompt for the bind password with `-W`. Use the DNS name covered by the certificate.

```bash
ldapwhoami -x -H ldaps://dc.example.org -D 'user@example.org' -W
ldapsearch -x -LLL -H ldaps://dc.example.org -D 'user@example.org' -W \
  -b 'DC=example,DC=org' '(sAMAccountName=user)' \
  lockoutTime msDS-User-Account-Control-Computed
```

The original check treated any nonzero `lockoutTime` as a current lockout. The timestamp can persist after the lockout duration expires. Where available, check the computed `LOCKOUT` bit (`0x10`) on the domain controller. A failed bind or missing attribute is inconclusive. Some servers do not support the Who Am I extension.
