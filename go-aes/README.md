# Protect short-lived Go cookies with authenticated encryption

I wanted a cookie that would stop working when the process restarted. The original helper generated a random 32-byte key at startup, prefixed a random 16-byte IV to an AES-CTR ciphertext and Base64url-encoded the result. That format provided no authentication. For cookies I would use an established session library or the authenticated construction below.

[Go example](main.go) using Go 1.24 or newer. `cipher.NewGCMWithRandomNonce` handles the nonce prefix. `Open` checks authentication before returning plaintext. This changes the format, so old cookies must be invalidated. The 32-byte key selects AES-256. AES also accepts 16 and 24 bytes.

A process-local key invalidates sessions on restart and prevents different replicas from reading each other’s cookies. If that is undesirable, use managed shared keys with a rotation plan. Bind the cookie name as associated data. Enforce expiry in the authenticated payload and set Secure, HttpOnly and an appropriate SameSite policy on the HTTP cookie. Encryption alone does not limit the lifetime.

[Original project settings before the Go 1.24 revision](dependencies.txt)
