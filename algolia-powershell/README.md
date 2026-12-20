# Query Algolia from PowerShell and tune a multilingual index

I used a `talks` index with title, description and transcript fields. The search client only needed a restricted search key. Index creation, settings and writes used separate credentials on a trusted machine.

```powershell
$app = $env:ALGOLIA_APPLICATION_ID
$headers = @{
    'X-Algolia-Application-Id' = $app
    'X-Algolia-API-Key' = $env:ALGOLIA_SEARCH_KEY
}
$uri = "https://$app-dsn.algolia.net/1/indexes/talks/query"
$body = @{ query = 'my'; hitsPerPage = 10 } | ConvertTo-Json
$result = Invoke-RestMethod -Method Post -Uri $uri -Headers $headers -ContentType 'application/json' -Body $body
$result.hits | Select-Object objectID, title
```

For indexing I used the write host `<app-id>.algolia.net`. Adding an object or settings can create an index. Use a stable `objectID` to replace a record predictably and wait for the indexing task before comparing search results.

The settings I wanted to test at `/1/indexes/talks/settings` are shown below.

```json
{
  "searchableAttributes": ["title", "description", "transcript"],
  "indexLanguages": ["en", "ru", "uk"],
  "queryLanguages": ["en", "ru", "uk"],
  "ignorePlurals": true
}
```

Attribute order gives title matches priority under the attribute ranking criterion. Test real singular and plural pairs for each language because language support varies. Record the current settings before changing a live index. [Algolia Search API](https://www.algolia.com/doc/rest-api/search/)
