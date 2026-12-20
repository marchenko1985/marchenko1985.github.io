# Interactive Brokers Web API OAuth

Finally get it working

In this note i will store reminder of how to connect to IBKR Web API using OAuth with private keys

## Prerequisites

First of all we need to create key pair and tokens

Visit:

https://ndcdyn.interactivebrokers.com/sso/Login?action=OAUTH&RL=1&ip2loc=US

Notes:

- `action=OAUTH` in url is required, once logged in you will be landed to OAuth configuration page
- you might want to crate separate keys for you paper account rather than live one
- but only one account can be logged in at the same time
- this keys can be used with 2FA enabled accounts as well and will bypass 2FA
- **important** consumer key **must be 9 UPPER CASE letters** - by mistake i saved something like `aBcDeFgHi` and nothing worked out, until i logged in again and realized that it was saved as `ABCDEFGHI`

Once you visit the page and confirmed OAuth action you will be asked to set consumer key, which should be nine letters only random string

You might use something like this to generate one:

```bash
openssl rand -base64 12 | tr -dc 'A-Za-z' | head -c 9
```

Once you pasted consumer key, press "Save Key" blue button

![screenshot](screen1.png)

Next, follow instructions and run

```bash
openssl genrsa -out private_signature.pem 2048
openssl rsa -in private_signature.pem -outform PEM -pubout -out public_signature.pem

openssl genrsa -out private_encryption.pem 2048
openssl rsa -in private_encryption.pem -outform PEM -pubout -out public_encryption.pem

# openssl dhparam -outform PEM 2048 -out dhparam.pem # fails with error: Extra option: "2048"
openssl dhparam -out dhparam.pem 2048
```

This commands will produce:

- dhparam.pem
- private_encryption.pem
- private_signature.pem
- public_encryption.pem
- public_signature.pem

Upload public_signature.pem, public_encryption.pem and dhparam.pem

![screenshot](screen2.png)

And finally press "Generate Tokens" in blue Access tokens section

![screenshot](screen3.png)

Before closing page make sure to save:

- CONSUMER_KEY
- ACCESS_TOKEN
- ACCESS_TOKEN_SECRET

in my case i have:

**tokens.ts**

```ts
export const CONSUMER_KEY = "xxxxxxxxx";
export const ACCESS_TOKEN = "xxxxxxxxxxxxxxxxxxxx";
export const ACCESS_TOKEN_SECRET = "xxxxxxxxxxxxxxxxxxxx==";
```

**Important:** your keys won't work immediatelly, you should wait at least one day, overnight, while servers are in maintanance, they will catch up new keys, in my case, while playing, i did created keys at evening, they did not worked, but at next morning everything started to work as expected

## How it works

First we are making

```
POST https://api.ibkr.com/v1/api/oauth/live_session_token
Authorization: OAuth realm="limited_poa", diffie_hellman_challenge="xxx", oauth_consumer_key="xxxxxxxxx", oauth_nonce="xxx", oauth_signature="xxx", oauth_signature_method="RSA-SHA256", oauth_timestamp="1772000185", oauth_token="xxx"
```

request with empty body and signed authorization header (signature of request params signed with our keys, see sources)

in response we receive

```json
{
  "diffie_hellman_response": "xxxxxxxxxxxxxxxxxxxxxx",
  "live_session_token_signature": "xxxxxxxxxxxxxxxxxxxxxx",
  "live_session_token_expiration": 1772086315633
}
```

then we are creating so called live session token using received `diffie_hellman_response` and our keys

Next, we need initialize our session by making

```
POST https://api.ibkr.com/v1/api/iserver/auth/ssodh/init
Content-Type: application/json
Authorization: OAuth realm="limited_poa", oauth_consumer_key="xxxxxxxxx", oauth_nonce="xxx", oauth_signature="xxx", oauth_signature_method="HMAC-SHA256", oauth_timestamp="1772000330", oauth_token="xxx"

{ "publish": true, "compete": true }
```

In response we will receive

```json
{
  "authenticated": true,
  "established": true,
  "competing": false,
  "connected": true,
  "message": "",
  "MAC": "01:00:00:00:00:01",
  "serverInfo": {
    "serverName": "JifZ22107",
    "serverVersion": "Build 10.44.1c, Feb 19, 2026 9:42:36 AM"
  },
  "hardware_info": "10000000|01:00:00:00:00:01"
}
```

Technically we are done and might call rest api endpoints

But before that here is one more request we are interested in

```
POST https://api.ibkr.com/v1/api/tickle
Authorization: OAuth realm="limited_poa", oauth_consumer_key="xxxxxxxxx", oauth_nonce="xxx", oauth_signature="xxx", oauth_signature_method="HMAC-SHA256", oauth_timestamp="1772000640", oauth_token="xxx"
```

it will respond with

```json
{
  "session": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
  "hmds": { "error": "no bridge" },
  "iserver": {
    "authStatus": {
      "authenticated": true,
      "established": true,
      "competing": false,
      "connected": true,
      "MAC": "01:00:00:00:00:01",
      "serverInfo": {
        "serverName": "JifZ22107",
        "serverVersion": "Build 10.44.1c, Feb 19, 2026 9:42:36 AM"
      },
      "hardware_info": "10000000|01:00:00:00:00:01"
    }
  }
}
```

It is expected that you will call this endpoint every minute to keep your session alive

Also, note `session` property - you will need it if you want to connect to websockets (see below)

## Rest API

Once we have our session initialized we might call rest endpoints like so

```
GET https://api.ibkr.com/v1/api/iserver/accounts
Authorization: OAuth realm="limited_poa", oauth_consumer_key="xxxxxxxxx", oauth_nonce="xxx", oauth_signature="xxx", oauth_signature_method="HMAC-SHA256", oauth_timestamp="1772000885", oauth_token="xxx"
```

And if everything fine you will receive your accounts response

All other requests works the same way

Here are few snippets you might want to try

**accounts.ts**

GET request without params

`accounts.ts`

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
}).then((r) => r.json());

console.log(data);
```

**search.ts**

POST request with body

`search.ts`

```typescript
import { buildApiAuthorizationHeader, initSession } from "./utils.ts";

const { liveSessionToken } = await initSession();
const method = "POST";
const url = "https://api.ibkr.com/v1/api/iserver/secdef/search";

const data = await fetch(url, {
  method,
  headers: {
    Authorization: buildApiAuthorizationHeader({ method, url, liveSessionToken }),
    "Content-Type": "application/json",
  },
  body: JSON.stringify({ symbol: "AAPL" }),
}).then((r) => r.json());

console.log(data);
```

**history.ts**

GET request with query params

`history.ts`

```typescript
import { buildApiAuthorizationHeader, initSession } from "./utils.ts";

const { liveSessionToken } = await initSession();
const method = "GET";
const url = "https://api.ibkr.com/v1/api/iserver/marketdata/history?conid=265598&bar=1d&period=1y";

const data = await fetch(url, {
  method,
  headers: {
    Authorization: buildApiAuthorizationHeader({ method, url, liveSessionToken }),
  },
}).then((r) => r.json());

console.log(data);
```

By intent leaving this samples to proof it works with differnt kinds of requests, key thing is authorization header

## WebSockets

Here is example that:

1. initializes session as described above
2. prepares websocket configurations
3. connects to it and simply prints incomming messages

`sockets.ts`

```typescript
import WebSocket from "ws";

import { buildWebSocketConfig, initSession } from "./utils.ts";

const { sessionId } = await initSession();
const { url, headers } = buildWebSocketConfig({ sessionId });

const socket = new WebSocket(url, { headers });

socket.on("open", () => {
  console.log("ws connected");
});

socket.on("message", (data) => {
  const text = typeof data === "string" ? data : data.toString();
  console.log(text);
});

socket.on("error", (error) => {
  console.error("ws error:", error.message);
});

socket.on("close", (code, reason) => {
  const reasonText = reason.toString();
  console.log(`ws closed code=${code} reason=${reasonText}`);
});
```

you should see messages like this:

wellcome message

```json
{ "topic": "system", "success": "username", "isFT": false, "isPaper": true }
```

your account info

```json
{"topic":"act","args":{"accounts":["accountid"],"acctProps":{...}}
```

heartbeat

```json
{ "topic": "system", "hb": 1772001296993 }
```

## Signatures

Here is the code used in samples

**utils.ts**

[Full example `utils.ts`](utils.ts)

Note: it does not rely on any 3rd party libraries, so as result, it should be possible to port it to any other language if needed

## Server

Here is small getting strated example for server

`server.ts`

```typescript
import { createServer } from "http";
import { buildApiAuthorizationHeader, initSession } from "./utils.ts";

const { liveSessionToken } = await initSession();

setInterval(async () => {
  const method = "POST";
  const url = "https://api.ibkr.com/v1/api/tickle";
  const result = await fetch(url, {
    method,
    headers: {
      Authorization: buildApiAuthorizationHeader({ method, url, liveSessionToken }),
    },
  }).then((r) => r.json());
  console.log(result.iserver.authStatus.authenticated && result.iserver.authStatus.connected ? "alive" : result);
}, 60_000);

createServer((req, res) => {
  if (req.url === "/") {
    res.writeHead(200, { "Content-Type": "application/json" }).end(JSON.stringify({ message: "Hello World!" }));
  } else if (req.url === "/accounts") {
    const method = "GET";
    const url = "https://api.ibkr.com/v1/api/iserver/accounts";
    fetch(url, {
      method,
      headers: {
        Authorization: buildApiAuthorizationHeader({ method, url, liveSessionToken }),
      },
    })
      .then((r) => r.json())
      .then((data) => {
        res.writeHead(200, { "Content-Type": "application/json" }).end(JSON.stringify(data));
      });
  } else if (req.url?.startsWith("/search")) {
    const symbol = new URL(req.url, `http://${req.headers.host}`).searchParams.get("symbol");
    if (!symbol) {
      res.writeHead(400, { "Content-Type": "application/json" }).end(JSON.stringify({ error: "symbol parameter is required" }));
      return;
    }

    const method = "POST";
    const url = "https://api.ibkr.com/v1/api/iserver/secdef/search";
    fetch(url, {
      method,
      headers: {
        Authorization: buildApiAuthorizationHeader({ method, url, liveSessionToken }),
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ symbol }),
    })
      .then((r) => r.json())
      .then((data) => {
        res.writeHead(200, { "Content-Type": "application/json" }).end(JSON.stringify(data));
      });
  } else {
    res.writeHead(404, { "Content-Type": "application/json" }).end(JSON.stringify({ error: "Not Found" }));
  }
}).listen(3000, () => console.log("open http://localhost:3000"));
```

Obviously it should be tuned, but might be used as starting point, key thing to remember is that such servers should keep session alive, and also you should think about cases when suddenly you become unauthorized, you should reinitilize your session once again and so on.

## Links

- [Reference](https://www.interactivebrokers.com/campus/ibkr-api-page/webapi-ref/) - actual docs are here
- [Changelog](https://www.interactivebrokers.com/campus/ibkr-api-page/web-api-changelog/) - keep an eye on changelog, especially deprecated endpoints
- [OpenApi](https://api.ibkr.com/gw/api/v3/api-docs) - actual open api schema
- [ibind](https://github.com/Voyz/ibind) - python client that supports token auth which inspired this note

[Original dependencies and project settings](dependencies.txt)
