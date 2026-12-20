# Page through a Jira JQL search in PowerShell

I needed completed tasks created and last updated during 2019. The original date bounds excluded December 31. An inclusive start and exclusive next year cover the full year in the Jira account’s timezone. This version uses the enhanced Jira Cloud search endpoint with preconfigured headers.

```powershell
$query = @'
issuetype = Task AND project in (AUTO, JS, RUA)
AND status in (Closed, Done)
AND created >= "2019-01-01" AND created < "2020-01-01"
AND updated >= "2019-01-01" AND updated < "2020-01-01"
ORDER BY created, key
'@
$params = @{
    jql = $query
    maxResults = 100
    fields = @('project','updated','status','summary','created')
}
$issues = @(
    do {
        $response = Invoke-RestMethod -Method Post -Headers $headers `
            -Uri "$baseUrl/rest/api/3/search/jql" -ContentType 'application/json' `
            -Body ($params | ConvertTo-Json)
        $response.issues
        if ($response.nextPageToken) { $params.nextPageToken = $response.nextPageToken }
    } while ($response.nextPageToken)
)
```

The old `/rest/api/3/search` example incremented `startAt` by 100. That can skip results if the server caps the page size. Follow the returned token here. The status and update fields describe the current issue. Use resolution dates or transition history for tasks completed during the year but edited later.
