# Swift Keychain

Small example of how to work with Keychin from Swift

![screenshot](screenshot.png)

[Full example `keychain.swift`](keychain.swift)

Notes: strange thing here, somehow Swift complains that `SecItemAdd` is an operation that may block main thread and should be done in background to not block UI, but at the same time `SecItemUpdate` does not
