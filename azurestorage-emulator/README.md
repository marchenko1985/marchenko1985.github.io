# Connect to the local Azure Storage Emulator

For the Windows emulator I used this connection string in the application settings.

```xml
<add key="StorageConnection" value="UseDevelopmentStorage=true" />
```

The old executable lived under `C:\Program Files (x86)\Microsoft SDKs\Azure\Storage Emulator`. Its replacement, [Azurite](https://learn.microsoft.com/azure/storage/common/storage-use-azurite), also supports the shortcut with the default loopback endpoints. Blob, Queue and Table use ports 10000, 10001 and 10002 respectively. Inside a container the loopback address points to that container, so use explicit endpoints when the emulator runs elsewhere.
