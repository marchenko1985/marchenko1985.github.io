# Sign in to Firebase after Active Directory authentication in .NET Core

Our office users already authenticated against Active Directory. To give them a Firebase session without maintaining a second password, the backend needed to vouch for a stable user ID.

In 2017 I used BouncyCastle.NetCore to read the service account key and jose-jwt to sign the custom token. The Firebase Admin SDK now handles that work. Initialize it on the server using application default credentials, then derive the UID from the authenticated directory identity. A directory object ID survives changes to a display name or email address.

```csharp
var customToken = await FirebaseAuth.DefaultInstance.CreateCustomTokenAsync(uid);
```

Return the token only to that authenticated client over HTTPS. The client exchanges it with `signInWithCustomToken(auth, customToken)`. The resulting session supplies an ID token for authenticated requests. Passing the custom token directly to an ID token verifier skips the exchange and fails.

[Firebase custom token documentation](https://firebase.google.com/docs/auth/admin/create-custom-tokens)
