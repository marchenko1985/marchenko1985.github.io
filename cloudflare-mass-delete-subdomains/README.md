# Preview a bulk Cloudflare DNS cleanup by suffix

I needed to retire records below one development subdomain. Select the exact zone ID first and use a scoped read token in `$headers` for the inventory. The leading dot in the suffix keeps the parent record out of the result.

```powershell
$suffix = '.dev3.example.org'
$page = 1
$matchesByName = do {
    $url = "https://api.cloudflare.com/client/v4/zones/$zoneId/dns_records?page=$page&per_page=100"
    $result = Invoke-RestMethod -Uri $url -Headers $headers -ErrorAction Stop
    if (!$result.success) { throw 'DNS inventory failed' }
    $result.result | Where-Object {
        $_.type -in 'A','CNAME' -and
        $_.name.TrimEnd('.').EndsWith($suffix, [StringComparison]::OrdinalIgnoreCase)
    } | Select-Object id, type, name, content
    $page++
} while ($page -le $result.result_info.total_pages)
$matchesByName | Sort-Object name
```

The old script removed every match. Finish pagination before modifying any record, since deletions shift later pages. Save the original definitions and review wildcard names and targets. For an approved deletion recheck the current record and use its ID, not a repeated name search.
