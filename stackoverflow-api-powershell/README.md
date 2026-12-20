# Page through Stack Overflow tag synonyms with PowerShell

I wanted synonym pairs for a search index. The [Stack Exchange API](https://api.stackexchange.com/docs/synonyms) supplies `from_tag` and `to_tag`. Follow `has_more` rather than calculating a page count from a separate total. Respect the returned backoff and watch the daily quota.

```powershell
$page = 1
do {
    $query = @{ site = 'stackoverflow'; pagesize = 100; page = $page }
    $response = Invoke-RestMethod -Uri 'https://api.stackexchange.com/2.3/tags/synonyms' -Body $query
    $response.items | Select-Object from_tag, to_tag
    if ($response.backoff) { Start-Sleep -Seconds $response.backoff }
    if ($response.quota_remaining -eq 0) { break }
    $page++
} while ($response.has_more)
```

Keep hyphens in the raw export. My display version replaced them with spaces, which changes the original tag names. For SQL exploration I also used [Data Explorer](https://data.stackexchange.com/).

## A separate Careers feed experiment

The retired Careers RSS feed had a final parenthesized location in each title. I split the location into city and region and emitted one row per category. The top combinations looked like this.

```text
Region        Category   Count
------        --------   -----
UK            java          34
UK            javascript    33
CA            java          27
CA            javascript    26
NY            java          23
Deutschland   java          23
allows remote javascript    22
CA            python        22
UK            c#            20
UK            php           20
```

`Group-Object Region, Category` counts assignments. A job with three categories contributes three rows, so grouping that expanded table by region alone inflates job counts.
