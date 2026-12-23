# Upload a folder to S3 in parallel without losing files with the same name

My 2017 C# utility ran one PUT per file with `Parallel.ForEach` and a default limit of ten workers. I could filter by filename pattern and creation time, recurse into subdirectories and run a dry run before uploading.

The easy mistake was in the object key. I used `Path.GetFileName(file)` for both the existence check and the upload. That works for a flat folder. Turn on recursion and both `east/report.csv` and `west/report.csv` become `report.csv`. One worker might skip the second file, or both might see an empty destination and overwrite each other.

## Keep the path and make the write conditional

Here's how I'd write the loop today with .NET 6+ and a recent AWSSDK.S3. Supply an existing S3 client, a bucket name and a local root directory. The example assumes a general purpose bucket and small files.

```csharp
var files = Directory.EnumerateFiles(root, "*.csv", SearchOption.AllDirectories);
var options = new ParallelOptions { MaxDegreeOfParallelism = 10 };

await Parallel.ForEachAsync(files, options, async (file, ct) =>
{
    var key = Path.GetRelativePath(root, file)
        .Replace(Path.DirectorySeparatorChar, '/');
    try
    {
        await s3.PutObjectAsync(new Amazon.S3.Model.PutObjectRequest
        {
            BucketName = bucket,
            Key = key,
            FilePath = file,
            IfNoneMatch = "*"
        }, ct);
    }
    catch (Amazon.S3.AmazonS3Exception e)
        when (e.StatusCode == System.Net.HttpStatusCode.PreconditionFailed)
    {
        Console.WriteLine($"Already present: {key}");
    }
});
```

The original used `GetObjectMetadata` and treated only a 404 as missing. A [conditional PUT](https://docs.aws.amazon.com/AmazonS3/latest/userguide/conditional-writes.html) lets S3 check the key during the write. A 412 means the key already exists. A 409 conflict needs a retry policy. The snippet lets that error surface.

Try the two report files in an empty bucket, then run the upload again. Expect two distinct keys on the first pass and two skips on the second. Edit one file and run it a third time. It still gets skipped. This is useful for immutable files. Synchronizing edits requires a different rule.
