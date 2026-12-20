# Upload a resized JPEG to Azure Blob Storage from Web Forms

The Web Forms sample used ImageResizer and `WindowsAzure.Storage` to crop an upload to 112 × 150. The encoder writes JPEG regardless of the input, so use a JPEG extension and media type. Rewind the stream before the storage client reads it.

```csharp
var storageAccount = CloudStorageAccount.Parse(ConfigurationManager.AppSettings["StorageConnectionString"]);
var blobClient = storageAccount.CreateCloudBlobClient();
var container = blobClient.GetContainerReference("cvphotos");
var fileName = Guid.NewGuid().ToString("N") + ".jpg";

using (var output = new MemoryStream())
{

  ImageBuilder.Current.Build(FileUpload.PostedFile.InputStream, output, new ResizeSettings
  {
    MaxWidth = 112,
    MaxHeight = 150,
    Mode = FitMode.Crop,
    Scale = ScaleMode.Both,
    Anchor = ContentAlignment.MiddleCenter,
    Format = "jpg"
  });

  var blockBlob = container.GetBlockBlobReference(fileName);
  blockBlob.Properties.ContentType = "image/jpeg";
  output.Seek(0, SeekOrigin.Begin);
  blockBlob.UploadFromStream(output);
  Image.ImageUrl = blockBlob.Uri.ToString();
  Image.Visible = true;
}
```

The container must already exist. Assigning its blob URL to an image control only works when the browser has permission to fetch it.
