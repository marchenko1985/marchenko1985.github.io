# Read portfolio positions through the IBKR Client Portal Gateway

I wanted a small local page showing positions. The gateway handled the interactive login and kept the session cookies. That let the page call the local API without embedding account credentials.

1. Start the official Java gateway with its supplied configuration and open `https://localhost:5000` on the same machine. The lab used a self-signed certificate. My attempt to replace it did not work. Keep the gateway on loopback and verify its certificate.
2. Complete the browser login. Safari downloaded the login response in my test. Checking the session endpoint was more useful than relying on that last page.
3. In the same gateway origin, list the accounts and request page zero of positions. The original demo page filtered a few stock symbols. Use the intended account explicitly when more than one is present.

```javascript
async function positions(accountId, page = 0) {
  const result = await fetch('/v1/api/portfolio/' + encodeURIComponent(accountId) +
    '/positions/' + page)
  if (!result.ok) throw Error('Gateway HTTP ' + result.status)
  return result.json()
}
```

`/v1/api/portfolio/accounts` identifies portfolio accounts. `/v1/api/iserver/auth/status` reports brokerage session state. Handle expiry and additional pages before reporting totals. I also tried an Electron wrapper to understand session handling. For periodic statements the [Flex report approach](../interactive-brokers-google-sheets/README.md) required less session management.
