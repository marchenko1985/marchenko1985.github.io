# Read Google Sheets with a service account in PowerShell 7

Enable the Sheets API and share the spreadsheet with the service account email as a viewer. Keep `credentials.json` outside the repository. Replace the spreadsheet ID and sheet name below.

The signed JWT goes to the token endpoint (`aud`). Its issuer (`iss`) is the service account, and the scope requests read-only access. Sheets receives the resulting access token. Compute both timestamps from the same Unix time so the assertion lifetime never exceeds an hour.

```powershell
$credentials = Get-Content -Raw credentials.json | ConvertFrom-Json

# header = base64url_encode(bytes(json_encode({ alg: "RS256", typ: "JWT" })))
$header = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -Compress -InputObject @{
        alg = "RS256"
        typ = "JWT"
      }))).TrimEnd('=').Replace('+', '-').Replace('/', '_')

$now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$payload = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -Compress -InputObject @{
        iss   = $credentials.client_email
        scope = "https://www.googleapis.com/auth/spreadsheets.readonly"
        aud   = "https://oauth2.googleapis.com/token"
        iat   = $now
        exp   = 3600 + $now
      }))).TrimEnd('=').Replace('+', '-').Replace('/', '_')

$rsa = [System.Security.Cryptography.RSA]::Create()
$rsa.ImportFromPem($credentials.private_key) # POI: we are signing token with private key from credentials.json
$signature = $rsa.SignData([System.Text.Encoding]::UTF8.GetBytes("$header.$payload"), [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
$rsa.Dispose()
$signature = [Convert]::ToBase64String($signature).TrimEnd('=').Replace('+', '-').Replace('/', '_')

$access_token = Invoke-RestMethod -Method Post -Uri "https://oauth2.googleapis.com/token" -Headers @{"Content-Type" = "application/x-www-form-urlencoded" } -Body @{
  grant_type = "urn:ietf:params:oauth:grant-type:jwt-bearer"
  assertion  = "$header.$payload.$signature"
} | Select-Object -ExpandProperty access_token

$spreadsheet = "xxxxxxx"
$range = "data!A:J"

$values = Invoke-RestMethod -Uri "https://sheets.googleapis.com/v4/spreadsheets/$spreadsheet/values/$range" -Headers @{"Authorization" = "Bearer $access_token" } | Select-Object -ExpandProperty values
$values
```

If token exchange succeeds but reading fails, check the spreadsheet sharing settings and the range separately. A valid token alone grants no access to a private file.
