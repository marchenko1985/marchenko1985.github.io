# Allow TLS 1.2 for a legacy Windows PowerShell request

An older .NET Framework client failed to create a secure channel with a TLS 1.2 endpoint. `SecurityProtocol` is a flags value. Use bitwise OR to add the flag once even if the script runs repeatedly.

```powershell
[Net.ServicePointManager]::SecurityProtocol =
    [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
```

This affects new connections across the process. Leave modern clients on the system default so they can negotiate newer versions. Protocol selection does not resolve an untrusted certificate or hostname mismatch.
