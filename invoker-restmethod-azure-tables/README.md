# Detect stale Azure Table writes with ETags in PowerShell

The original 2015 experiment used Shared Key Lite and `Invoke-WebRequest` so I could read `$response.Headers.ETag` along with the JSON body. Keep the complete tag, including quotes. A conditional read with `If-None-Match` and a conditional update with `If-Match` answer different questions.

## Reproduce the 2024 write conflict

The [Azurite example](azurite.ps1.txt) creates a test table and entity on the local emulator. It expects the emulator account key in `AZURITE_ACCOUNT_KEY`. Use a fresh instance and PowerShell 7. The last request is expected to fail.

1. Both clients retrieve the same entity and save its current ETag.
2. Client 2 sends a MERGE with its saved `If-Match` value. Success changes the entity’s ETag.
3. Client 1 sends its own modified body with the original ETag. The service returns `412 Precondition Failed` and `UpdateConditionNotSatisfied`.

The old listing accidentally sent client 2’s body twice. The stale tag still caused a conflict, but correcting the body makes the lost update easier to see. Reread the entity and reconcile the changes before a retry. Using `*` would discard this protection.

The emulator URL includes the account name in its path. For live storage use HTTPS and a supported Azure client. [Update Entity reference](https://learn.microsoft.com/rest/api/storageservices/update-entity).
