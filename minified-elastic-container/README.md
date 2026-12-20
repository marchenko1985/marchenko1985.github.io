# Build a small Elasticsearch fixture with the original analysis settings

The 8.5.0 experiment took up to 1,000 documents per index. I wanted comparable search behavior on a laptop. Copying only documents missed custom analyzers and mappings. A small sample also changes relevance scores because term statistics depend on the corpus.

For each approved index, record `_settings`, `_mapping` and the relevant aliases. Keep the analysis settings referenced by the mappings. Use synthetic or sanitized documents and remove internal identifiers before saving `data.json`. Recreate the analyzer definitions before indexing. The original script created aliases last.

The bulk request alternates one action line with one source line and ends with a newline. This PowerShell fragment assumes a fresh local index and approved fixture records.

```powershell
$lines = foreach ($doc in $item.docs) {
    ConvertTo-Json -Compress -InputObject @{ index = @{ _index = 'fixture'; _id = $doc._id } }
    ConvertTo-Json -Depth 100 -Compress -InputObject $doc._source
}
if ($lines) {
    $body = (@($lines) -join "`n") + "`n"
    $result = Invoke-RestMethod -Method Post -Uri "$endpoint/_bulk" -Headers $headers -ContentType 'application/x-ndjson' -Body ([Text.Encoding]::UTF8.GetBytes($body))
    if ($result.errors) { throw 'Inspect individual bulk item errors' }
}
```

Refresh the fixture before checking counts and comparing `_analyze` output and representative queries. A successful HTTP status can hide failed bulk items. The old Dockerfile copied the Elasticsearch data directory into an image. That can preserve sensitive data in layers and depends on internal storage formats. Seed a clean local instance from the fixture instead. Use supported snapshots for backups.
