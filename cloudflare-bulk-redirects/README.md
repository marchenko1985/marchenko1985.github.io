# Adding one Cloudflare Bulk Redirect with PowerShell

The part I wanted to remember was the JSON shape. Even when adding one URL, the list items endpoint takes an array. Each item wraps its settings in a `redirect` object.

My script listed the account's lists, read the items in one redirect list and appended a permanent redirect. This reconstruction prints the request body locally.

```powershell
$items = @(
    @{
        redirect = @{
            source_url  = 'https://old.example.org/guide'
            target_url  = 'https://new.example.org/docs/'
            status_code = 301
        }
    }
)
$body = ConvertTo-Json -InputObject $items -Depth 5
$body
```

Passing the array through the pipeline enumerates it. With one item that can leave a bare object. Passing the whole array to `-InputObject` preserves the outer brackets.

For an existing redirect list, set the account and list IDs and supply a scoped Cloudflare API token through the environment. The final POST appends the item and can change live traffic if a rule already uses the list.

```powershell
$base = "https://api.cloudflare.com/client/v4/accounts/$accountId/rules/lists"
$headers = @{ Authorization = "Bearer $env:CLOUDFLARE_API_TOKEN" }
$lists = Invoke-RestMethod $base -Headers $headers
$lists.result | Select-Object id, name, kind

$uri = "$base/$listId/items"
$current = Invoke-RestMethod $uri -Headers $headers
$current.result | Select-Object id, created_on, redirect
```

Check that the list kind is `redirect` and inspect subsequent pages using the returned cursor before deciding a source URL is missing. After replacing the example URLs and rebuilding the body, submit the change.

```powershell
$job = Invoke-RestMethod $uri -Method Post -Headers $headers -ContentType 'application/json' -Body $body
$operation = $job.result.operation_id
$status = Invoke-RestMethod "$base/bulk_operations/$operation" -Headers $headers
$status.result
```

List writes are asynchronous. Repeat the status GET until the job completes or fails. Read the list back and verify that an enabled Bulk Redirect Rule references it. A successful list update alone doesn't activate a new list. Test the source URL with `curl -I` and inspect the status and Location before relying on a browser that might have cached a 301.

The experiment also selected item IDs older than five hours. That was useful for inspecting a temporary list. Age alone doesn't tell me which redirects are safe to remove from a shared list.
