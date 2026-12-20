# Update a Confluence Cloud page without losing the version number

My PowerShell and Python examples used the same read, edit and update sequence. Retrieve `body.storage` and `version` together. Keep the page title and advance its version exactly once. This example prepares a replacement body for a scratch page with the historical v1 API.

```powershell
$uri = "https://example.atlassian.net/wiki/rest/api/content/$pageId"
$page = Invoke-RestMethod -Uri "$($uri)?expand=body.storage,version" -Headers $headers
$payload = @{
    type = 'page'
    title = $page.title
    version = @{ number = $page.version.number + 1 }
    body = @{ storage = @{
        representation = 'storage'
        value = '<p>Hello World from PowerShell</p>'
    }}
} | ConvertTo-Json -Depth 8
```

Inspect the payload before sending a PUT to `$uri` with JSON content type. This replaces the entire body. For a small change, edit `$page.body.storage.value` while preserving the rest. On a conflict fetch the latest page and reapply the edit. In Python I used `json.dumps` for the same nested object.

`Content body cannot be converted to new editor format` is a separate failure. Check the [storage format](https://confluence.atlassian.com/doc/confluence-storage-format-790796544.html), escaping and supported markup before retrying.
