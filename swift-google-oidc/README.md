# Sign in to Google on iOS and read a spreadsheet with PKCE

I wanted an iOS app to read a Google Sheet. Many examples assumed a web backend with a client secret. A native app is a public client. The [Swift prototype](GoogleOpenIdConnectApp.swift) follows the authorization code exchange and lists Drive files. The Sheets request was a separate test. For a new app I would use Google Sign-In or AppAuth with a system authentication session.

1. Register an iOS OAuth client for the bundle ID, configure the consent screen and enable Sheets. Register the reversed client ID as a URL scheme in the app target. The callback must match the client configuration, including the slash and path.
2. Generate a fresh verifier and state for every sign-in. Keep them for that session. Send the S256 challenge to the authorization endpoint. Request only the scopes needed, such as `https://www.googleapis.com/auth/spreadsheets.readonly`. The historical demo requested broader Drive access.
3. Open the system browser session. On return, validate the callback and state, handle cancellation, then exchange the code via `https://oauth2.googleapis.com/token` using the original redirect URI and verifier.
4. Use the access token with `spreadsheets.values.get`. Use an ID token only for identity after validation. For offline access retain a refresh token securely when provided. A later exchange may omit it.

```swift
import Foundation
import CryptoKit

func challenge(for verifier: String) -> String {
    let digest = SHA256.hash(data: Data(verifier.utf8))
    return Data(digest).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}
```

The prototype used Safari view presentation and preferences while experimenting. Use `ASWebAuthenticationSession` for a manual flow and [Keychain](../../01/swift-keychain/README.md) for credentials. For a widget, give both targets the same App Group and share a minimal cached display value. A shared UserDefaults suite is unsuitable for bearer tokens.
