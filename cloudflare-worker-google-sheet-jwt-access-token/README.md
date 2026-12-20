# Read a Google Sheets range from a Cloudflare Worker

The spreadsheet was shared with a Google service account. I first verified the same request from a shell and Node.js, then moved the signing step to Web Crypto in the Worker runtime. A service account assertion and the access token used by Sheets are different credentials.

1. Store the service account email and PKCS#8 private key as Worker secrets. Use a short-lived identity mechanism if available. Share only the required sheet with the account as a viewer.
2. Build an RS256 JWT assertion. Set `iss` to the account email, `aud` to `https://oauth2.googleapis.com/token` and `scope` to `https://www.googleapis.com/auth/spreadsheets.readonly`. Use Unix seconds for `iat` and an expiry no more than one hour later.
3. Import the decoded PEM bytes as `pkcs8` for `RSASSA-PKCS1-v1_5` with SHA-256. Sign the UTF-8 bytes of the Base64url header and payload joined by a dot. Encode the signature as unpadded Base64url. A maintained JWT library can handle these details.
4. Exchange the assertion and request the fixed range. The helper below assumes caller authorization has already succeeded.

```javascript
async function readRows(assertion, spreadsheetId) {
  const exchange = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion
    })
  })
  if (!exchange.ok) throw Error('Token exchange failed: ' + exchange.status)
  const { access_token } = await exchange.json()
  const range = encodeURIComponent('Sheet1!A:B')
  const url = 'https://sheets.googleapis.com/v4/spreadsheets/' + spreadsheetId + '/values/' + range
  const result = await fetch(url, {headers: {Authorization: 'Bearer ' + access_token}})
  if (!result.ok) throw Error('Sheets read failed: ' + result.status)
  return (await result.json()).values ?? []
}
```

Keep the sheet ID and range under server control. CORS alone cannot protect a private sheet from unauthorized callers. In Google Cloud I could instead use `google.auth.GoogleAuth` with the runtime’s attached identity. [Service account flow](https://developers.google.com/identity/protocols/oauth2/service-account)
