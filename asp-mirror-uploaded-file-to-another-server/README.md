# Mirror ASP.NET uploads or store them once on a separate file server

I was testing how two Web Forms sites could share uploaded files without mounting a UNC share. I tried two designs.

## Save locally and mirror

The page saved the upload in `App_Data`. `WebClient.UploadFile` then posted a multipart request to `Upload.ashx` on the second site. Its `IHttpHandler` read `Request.Files[0]` and saved a second copy.

A failed transfer leaves the first copy intact and the mirror out of date. If both copies are required, record a pending operation and retry under the same file ID. The first prototype had no authentication or validation.

## Use one storage service

In the second design an `RFS` helper sent the uploaded stream to a separate server. `Upload` returned the remote URI. The site stored that reference instead of writing a local copy. A separate `Delete` method asked the service to remove the file.

```csharp
Uri Upload(HttpPostedFile file);
bool Delete(string url);
```

The old handlers used a shared key and accepted client filenames or URLs. For a replacement, authenticate the caller, authorize access to each object and let the server assign an opaque storage ID. Keep uploads outside executable paths. A delete should resolve that ID inside the storage service. The client should never choose a filesystem path.

The first design needs reconciliation. The second makes the storage service part of every upload and needs cleanup if saving the database reference fails.
