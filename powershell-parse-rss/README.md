# Exporting one employer’s RSS vacancies to CSV with PowerShell

The old HeadHunter feed put the employer in the channel title and the vacancies in separate items. To keep the company name when merging exports, copy it onto every row.

The original script iterated through hundreds of thousands of numeric employer IDs. This version works from one saved UTF-8 feed and keeps the original ID-based filename.

```powershell
$employerId = 123
[xml]$feed = Get-Content -LiteralPath "./$employerId.xml" -Raw -Encoding utf8
$channel = $feed.rss.channel
$company = ([string]$channel.title) -replace '^HeadHunter Vacancies - ', ''
if ($channel.item) {
    $channel.item |
        Select-Object pubDate, title, link, @{Name='companyName'; Expression={$company}} |
        Export-Csv -LiteralPath "./$employerId.csv" -Encoding utf8 -NoTypeInformation
}
```

An empty feed leaves the output untouched. Check for stale files if you reuse a directory. To inspect a feed interactively, see [reading RSS items](../powershell-rss-reader/README.md).
