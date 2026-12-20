# Inspect tokenization and stemming with the Elasticsearch Analyze API

Use the index endpoint for a custom analyzer. My Russian test sentence (“Mother washed the window frame”) included HTML to check whether the tags survived analysis.

```powershell
$body = @{ analyzer = 'my_analyzer'; text = 'Мама <b>мыла</b> раму' } | ConvertTo-Json
$result = Invoke-RestMethod -Method Post -Uri 'http://localhost:9200/cvlist/_analyze' `
    -ContentType 'application/json; charset=utf-8' -Body $body
$result.tokens | Select-Object token, position, start_offset, end_offset
```

Compare with the same sentence without markup. Add `"explain": true` to inspect individual stages.
