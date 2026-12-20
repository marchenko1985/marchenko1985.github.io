# Save and update a generic password in Swift Keychain

In the [SwiftUI demo](keychain.swift), `kSecAttrService` and `kSecAttrAccount` identify a generic password. The service is a string. `https://github.com` and `https://github.com/` can therefore identify different items.

`save` tries `SecItemUpdate` first and calls `SecItemAdd` only for `errSecItemNotFound`. Check the OSStatus before decoding the data returned by `SecItemCopyMatching`. Deleting uses the same identifying attributes. Test with a disposable value and verify that the final read reports a missing item.

Xcode warned me that `SecItemAdd` could block the UI, while I saw no equivalent warning for `SecItemUpdate`. Either can block. Move synchronous Keychain work off the main actor and return to it for UI updates. Declaring an async wrapper alone does not guarantee background execution.

The demo does not request `kSecAttrSynchronizable`, so it does not demonstrate iCloud synchronization.
