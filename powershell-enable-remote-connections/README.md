# Open a PowerShell remoting session with Kerberos

On a managed Windows domain network, enable remoting on the target from an elevated prompt with `Enable-PSRemoting` if policy permits. From the client use the server name so Kerberos can authenticate it.

```powershell
Test-WSMan -ComputerName Server01 -Authentication Kerberos
Enter-PSSession -ComputerName Server01 -Authentication Kerberos
```

I had used port 90 on a custom listener. Specify `-Port 90` only if the server and firewall are configured for it. A wildcard TrustedHosts entry is unnecessary here. Outside a domain use a validated HTTPS listener.
