# Trace a WebAuthn registration and sign-in in Node.js

I started with the phone prompt that offers Face ID after a password login. The server never receives the biometric. The authenticator uses a credential scoped to the relying party. The same mechanism can support passwordless sign-in when account setup and recovery allow it.

## Registration

The [local server](index.js.txt) exposes `/register` and `/complete-registration`. The [browser page](index.html.txt) calls `navigator.credentials.create`. The server issues a fresh 32-byte challenge and a user handle. The browser needs binary values for the challenge and handle, so decode the Base64url strings before passing them to WebAuthn.

Validate the response against the original authenticated enrollment session, expected origin, RP ID, challenge and operation type `webauthn.create`. Enforce user presence and the required verification policy. Save the credential ID, public key, algorithm and relevant authenticator metadata against the account. A user may register multiple credentials. Use an opaque stable handle in place of the demo’s encoded username.

## Sign-in

The username-first demo sends allowed credential IDs and another challenge from `/login`. `navigator.credentials.get` returns an assertion for `/complete-login`. Verify the account binding, challenge, origin, `webauthn.get`, RP ID hash, flags and signature. The signed bytes include the authenticator data followed by the SHA-256 digest of the **original** clientDataJSON bytes. Re-serializing the parsed JSON can change that digest.

I tried both ES256 and RS256. The hand-written signature conversion in the demo assumes fixed component positions. Use a maintained WebAuthn server library to handle the encodings and full verification procedure. Bind each challenge to a session, expire it and consume it once. Test replay rejection and a second credential before trusting the flow.

The sample runs on localhost and keeps users in memory. It omits production session handling and complete validation. [Interactive walkthrough](https://webauthn.io/) · [WebAuthn guide](https://webauthn.guide/)
