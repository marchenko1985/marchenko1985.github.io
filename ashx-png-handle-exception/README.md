# Return a PNG placeholder when an ASP.NET image handler fails

The page requested an image, so a normal HTML error page left a broken image. I used a small bitmap to show a message in the same space. Buffer the image before writing the response so a partial PNG cannot precede the fallback.

```csharp
static byte[] Placeholder()
{
    using (var image = new System.Drawing.Bitmap(200, 32))
    using (var graphics = System.Drawing.Graphics.FromImage(image))
    using (var stream = new System.IO.MemoryStream())
    {
        graphics.Clear(System.Drawing.Color.White);
        graphics.DrawString("Image unavailable", System.Drawing.SystemFonts.DefaultFont,
                            System.Drawing.Brushes.Gray, 4, 4);
        image.Save(stream, System.Drawing.Imaging.ImageFormat.Png);
        return stream.ToArray();
    }
}
```

In the handler, log the exception privately. Set `Response.ContentType` to `image/png` and call `Response.BinaryWrite(Placeholder())` for the fallback. Disable caching of temporary failures. My original handler drew `ex.Message` directly, which could reveal internal details.

This was a Windows .NET Framework experiment. A prebuilt image avoids depending on System.Drawing in a server error path.
