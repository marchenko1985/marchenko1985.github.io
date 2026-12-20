import crypto from "crypto";
import fs from "fs";
import { CONSUMER_KEY, ACCESS_TOKEN, ACCESS_TOKEN_SECRET } from "./tokens.ts";

const BASE_URL = "https://api.ibkr.com/v1/api";
const OAUTH_REALM = "limited_poa";

const privateSignatureKey = fs.readFileSync("private_signature.pem", "utf8");
const privateEncryptionKey = fs.readFileSync("private_encryption.pem", "utf8");
const dhPrimeHex = parseDhPrimeFromPem("dhparam.pem");

/**
 * Decrypts configured access token secret with private encryption key.
 */
const accessTokenSecretBytes = crypto.privateDecrypt(
  {
    key: privateEncryptionKey,
    padding: crypto.constants.RSA_PKCS1_PADDING,
  },
  Buffer.from(ACCESS_TOKEN_SECRET, "base64"),
);

type HttpMethod = "GET" | "POST" | "PUT" | "DELETE";

type HeaderParams = Record<string, string>;

type InitSessionResult = {
  liveSessionToken: string;
  sessionId: string;
};

type WsConnectionConfig = {
  url: string;
  headers: {
    "User-Agent": string;
    Cookie: string;
  };
};

/**
 * Initializes IBKR session state required for authenticated API and websocket calls.
 *
 * Steps:
 * 1) Request live session token.
 * 2) Initialize SSO session.
 * 3) Tickle the gateway and return websocket session id.
 */
export async function initSession(): Promise<InitSessionResult> {
  const liveSessionToken = await requestLiveSessionToken();

  const ssodhUrl = `${BASE_URL}/iserver/auth/ssodh/init`;

  await fetch(ssodhUrl, {
    method: "POST",
    headers: {
      Authorization: buildApiAuthorizationHeader({
        method: "POST",
        url: ssodhUrl,
        liveSessionToken,
      }),
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ publish: true, compete: true }),
  }).then((response) => response.json());

  const tickleUrl = `${BASE_URL}/tickle`;
  const tickle = (await fetch(tickleUrl, {
    method: "POST",
    headers: {
      Authorization: buildApiAuthorizationHeader({
        method: "POST",
        url: tickleUrl,
        liveSessionToken,
      }),
    },
  }).then((response) => response.json())) as { session?: unknown };

  const sessionId = typeof tickle.session === "string" ? tickle.session : "";
  if (!sessionId) {
    console.log(tickle);
    throw new Error("tickle response does not include session id");
  }

  return { liveSessionToken, sessionId };
}

/**
 * Builds OAuth Authorization header for regular API calls.
 *
 * Signature algorithm: HMAC-SHA256.
 * Signing key: base64-decoded live session token.
 */
export function buildApiAuthorizationHeader(input: { method: HttpMethod; url: string; liveSessionToken: string }): string {
  const oauthParams: HeaderParams = {
    oauth_consumer_key: CONSUMER_KEY,
    oauth_nonce: crypto.randomBytes(16).toString("hex"),
    oauth_signature_method: "HMAC-SHA256",
    oauth_timestamp: Math.floor(Date.now() / 1000).toString(),
    oauth_token: ACCESS_TOKEN,
  };

  const baseString = buildBaseString(input.method, input.url, oauthParams);
  const signature = crypto.createHmac("sha256", Buffer.from(input.liveSessionToken, "base64")).update(baseString).digest("base64");

  return buildAuthorizationHeader({
    ...oauthParams,
    oauth_signature: encodeURIComponent(signature),
  });
}

/**
 * Builds websocket connection configuration.
 *
 * Websocket auth in this demo uses oauth_token query param plus `api` cookie from tickle.
 */
export function buildWebSocketConfig(input: { sessionId: string }): WsConnectionConfig {
  return {
    url: `wss://api.ibkr.com/v1/api/ws?oauth_token=${ACCESS_TOKEN}`,
    headers: {
      "User-Agent": "ClientPortalGW/1",
      Cookie: `api=${input.sessionId}`,
    },
  };
}

/**
 * Requests a live session token using RSA-signed OAuth + Diffie-Hellman exchange.
 *
 * Cross-language note:
 * - `generateKeys("hex")` gives DH public value (challenge = g^a mod p).
 * - `computeSecret(serverPublic)` gives shared secret (B^a mod p).
 *
 * This is equivalent to manual modular exponentiation from the first brute-force version.
 */
async function requestLiveSessionToken(): Promise<string> {
  const url = `${BASE_URL}/oauth/live_session_token`;
  const method = "POST";

  const dh = crypto.createDiffieHellman(Buffer.from(dhPrimeHex, "hex"), 2);
  const diffieHellmanChallenge = dh.generateKeys("hex");

  const oauthParams: HeaderParams = {
    diffie_hellman_challenge: diffieHellmanChallenge,
    oauth_consumer_key: CONSUMER_KEY,
    oauth_nonce: crypto.randomBytes(16).toString("hex"),
    oauth_signature_method: "RSA-SHA256",
    oauth_timestamp: Math.floor(Date.now() / 1000).toString(),
    oauth_token: ACCESS_TOKEN,
  };

  const baseString = `${accessTokenSecretBytes.toString("hex")}${buildBaseString(method, url, oauthParams)}`;
  const signature = crypto.createSign("RSA-SHA256").update(baseString).sign(privateSignatureKey, "base64");

  const response = (await fetch(url, {
    method,
    headers: {
      Authorization: buildAuthorizationHeader({
        ...oauthParams,
        oauth_signature: encodeURIComponent(signature),
      }),
    },
  }).then((result) => result.json())) as { diffie_hellman_response?: unknown };

  const serverPublic = typeof response.diffie_hellman_response === "string" ? response.diffie_hellman_response : "";
  if (!serverPublic) {
    console.log(response);
    throw new Error("live_session_token response does not include diffie_hellman_response");
  }

  const sharedSecret = dh.computeSecret(Buffer.from(serverPublic, "hex"));

  return crypto.createHmac("sha1", sharedSecret).update(accessTokenSecretBytes).digest("base64");
}

/**
 * Creates OAuth base string from method, url and sorted raw OAuth parameters.
 */
function buildBaseString(method: string, url: string, params: HeaderParams): string {
  /**
   * Sorts params by key and joins them into `key=value&...` string.
   */
  const sortedParams = Object.entries(params)
    .sort(([keyA], [keyB]) => keyA.localeCompare(keyB))
    .map(([key, value]) => `${key}=${value}`)
    .join("&");
  return `${method.toUpperCase()}&${encodeURIComponent(url)}&${encodeURIComponent(sortedParams)}`;
}

/**
 * Formats OAuth key-value pairs as Authorization header.
 */
function buildAuthorizationHeader(params: HeaderParams): string {
  const pairs = Object.entries(params)
    .sort(([keyA], [keyB]) => keyA.localeCompare(keyB))
    .map(([key, value]) => `${key}="${value}"`)
    .join(", ");

  return `OAuth realm="${OAUTH_REALM}", ${pairs}`;
}

/**
 * Extracts DH prime (`p`) from PEM-encoded DH parameters.
 *
 * The parser reads ASN.1 DER sequence and returns first INTEGER value as hex.
 */
function parseDhPrimeFromPem(path: string): string {
  const pem = fs.readFileSync(path, "utf8");
  const base64 = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Buffer.from(base64, "base64");

  let offset = 0;
  if (der[offset++] !== 0x30) {
    throw new Error("invalid dhparam: expected sequence");
  }

  const sequenceLength = readAsn1Length(der, offset);
  offset += sequenceLength.bytes;

  if (der[offset++] !== 0x02) {
    throw new Error("invalid dhparam: expected prime integer");
  }

  const primeLength = readAsn1Length(der, offset);
  offset += primeLength.bytes;

  return der
    .slice(offset, offset + primeLength.length)
    .toString("hex")
    .replace(/^00+/, "");
}

/**
 * Reads ASN.1 length field from DER buffer.
 */
function readAsn1Length(buffer: Buffer, offset: number): { length: number; bytes: number } {
  const first = buffer[offset];
  if ((first & 0x80) === 0) {
    return { length: first, bytes: 1 };
  }

  const valueBytes = first & 0x7f;
  let length = 0;
  for (let index = 0; index < valueBytes; index += 1) {
    length = (length << 8) + buffer[offset + 1 + index];
  }

  return { length, bytes: 1 + valueBytes };
}
