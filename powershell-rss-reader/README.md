# Reading RSS headlines with PowerShell

An RSS 2.0 feed nests the entries under `rss.channel.item`. PowerShell's `Invoke-RestMethod` already returns the items for an RSS feed, so the explicit `WebClient` download and XML cast from the original BBC example are optional.

```powershell
$items = Invoke-RestMethod -Uri 'https://feeds.bbci.co.uk/news/business/rss.xml'
$items | Select-Object title, pubDate | Format-Table -AutoSize
```

Keep `Format-Table` at the end for display. To [write a CSV](../powershell-parse-rss/README.md), pipe the selected objects directly to `Export-Csv` instead.
