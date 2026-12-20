# Count Confluence Cloud pages by their latest editor

The first result was 633 for my account. I had called this a count of posts by author, but `version.by` identifies who made the current version. Editing someone else’s page shifts the count. The original request also lacked a content type filter.

```powershell
$base = 'https://example.atlassian.net/wiki'
$next = '/rest/api/content?type=page&expand=version.by&limit=200'
$editors = while ($next) {
    $page = Invoke-RestMethod -Uri ($base + $next) -Headers $headers
    foreach ($item in $page.results) {
        $item.version.by.accountId
    }
    $next = $page._links.next
}
$editors | Group-Object | Sort-Object Count -Descending | Select-Object Count, Name
```

This uses the historical v1 response shape, relative pagination links and preconfigured authorization headers. Group by stable account ID because display names can collide. For original authors use the creator field instead. Results include only content visible to the caller.
