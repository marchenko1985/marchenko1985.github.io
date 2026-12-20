# Connect to the Interactive Brokers Web API with OAuth 1.0a

Two details cost me time. The consumer key in the IBKR registration screen needed **nine uppercase letters**. My mixed-case value failed. Newly registered credentials also took until after overnight maintenance to work in my test. Check those before debugging every request signature.

## What the sample expects

I used the [IBKR OAuth registration screen](https://ndcdyn.interactivebrokers.com/sso/Login?action=OAUTH&RL=1&ip2loc=US). The `action=OAUTH` parameter brought me to the configuration page after login. Use a paper account for experiments and check for other active brokerage sessions before starting one.

Follow the current [IBKR documentation](https://www.interactivebrokers.com/campus/ibkr-api-page/webapi-ref/) for enrollment. I registered separate public signing and encryption keys and the DH parameters. The [historical TypeScript helper](utils.ts) expects `private_signature.pem`, `private_encryption.pem` and `dhparam.pem` in the working directory. Supply `CONSUMER_KEY`, `ACCESS_TOKEN` and `ACCESS_TOKEN_SECRET` from a private local `tokens.ts`. Keep these files, responses and session IDs out of logs and version control.

## Separate authentication from the brokerage session

1. `initSession()` requests a live session token through `POST /oauth/live_session_token`. Keep track of its expiration. The archived helper does not demonstrate all response validation required for production.
2. `POST /iserver/auth/ssodh/init` initializes brokerage access. Check that the returned session is authenticated and connected.
3. `POST /tickle` returns the session ID. My client called it roughly once a minute while active. A keepalive cannot renew an expired token.

The REST code uses `liveSessionToken`. The WebSocket setup uses `sessionId`. Mixing them up makes a working REST login look like a socket problem.

## Try a read-only request

This version checks the HTTP status and prints only the response field names. Run it with the [original project settings](dependencies.txt) in a private test environment.

```typescript
import { buildApiAuthorizationHeader, initSession } from "./utils.ts";

const { liveSessionToken } = await initSession();

const method = "GET";
const url = "https://api.ibkr.com/v1/api/iserver/accounts";

const data = await fetch(url, {
  method,
  headers: {
    Authorization: buildApiAuthorizationHeader({ method, url, liveSessionToken }),
  },
});
if (!data.ok) throw new Error("IBKR HTTP " + data.status);

console.log(Object.keys(await data.json()));
```

I used `POST /iserver/secdef/search` with `{"symbol":"AAPL"}` to look up contracts, then `GET /iserver/marketdata/history?conid=265598&bar=1d&period=1y` for daily bars. Pass the full URL including query parameters to the authorization helper. Market data permissions still apply.

For streaming, pass the session ID to `buildWebSocketConfig` and use its URL and headers with `ws`. Establishing a connection alone does not subscribe to prices. My original server wrapper was a local experiment. Avoid exposing brokerage access through an unauthenticated relay.

See the [IBKR changelog](https://www.interactivebrokers.com/campus/ibkr-api-page/web-api-changelog/), [OpenAPI description](https://api.ibkr.com/gw/api/v3/api-docs) and [ibind](https://github.com/Voyz/ibind), the Python client that inspired the experiment.
