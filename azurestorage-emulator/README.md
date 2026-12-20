# Azure Storage Emultaior

Where is: `C:\Program Files (x86)\Microsoft SDKs\Azure\Storage Emulator`

Init: `AzureStorageEmulator.exe init  /server .\\`

Account name: `devstoreaccount1`
Account key: `Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw==`

```xml
<appSettings>
  <add key="StorageConnectionString" value="UseDevelopmentStorage=true" />
</appSettings>
```

```
DefaultEndpointsProtocol=http;AccountName=devstoreaccount1;

AccountKey=Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw==;

BlobEndpoint=http://127.0.0.1:10000/devstoreaccount1;

TableEndpoint=http://127.0.0.1:10002/devstoreaccount1;

QueueEndpoint=http://127.0.0.1:10001/devstoreaccount1;
```
