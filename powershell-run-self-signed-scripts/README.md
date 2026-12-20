# Sign a local PowerShell script with a code-signing certificate

My original Windows SDK 7.0A setup used MakeCert and selected the first certificate in the personal store. On a newer Windows machine I’d keep the certificate returned by `New-SelfSignedCertificate` so there’s no ambiguity when several are installed.

```powershell
$cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject 'CN=Local script signing' -CertStoreLocation Cert:\CurrentUser\My
$path = '.\ImagesShedule.ps1'
Set-AuthenticodeSignature -FilePath $path -Certificate $cert -HashAlgorithm SHA256
Get-AuthenticodeSignature -FilePath $path | Select-Object Status, StatusMessage
```

Signing and trusting the signer are separate steps. A self-signed certificate can produce `NotTrusted`. Verify the signer and the trust chain before relying on the script. Editing the file requires signing it again.

The original example set `AllSigned`. That policy requires a trusted signature even on local scripts. Check the effective settings with `Get-ExecutionPolicy -List` before changing anything.
