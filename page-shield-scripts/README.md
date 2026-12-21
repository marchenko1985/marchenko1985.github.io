# Which external script hosts did Cloudflare Page Shield see?

I wanted one list across several zones. Looking at full script URLs made the list unnecessarily long because the same host could serve many files and versions. I kept the zone ID beside each observation so I could trace a surprising host back to the site.

This PowerShell example accepts the zone IDs explicitly. Set `CF_API_TOKEN` to a token with read access to Page Shield on those zones. The two environment variables for zone IDs are examples.

```powershell
$zones = @($env:ZONE_A, $env:ZONE_B)
$owned = @('example.org')
$headers = @{ Authorization = "Bearer $env:CF_API_TOKEN" }

$rows = foreach ($zone in $zones) {
    if (!$zone) { continue }
    $page = 1
    do {
        $uri = "https://api.cloudflare.com/client/v4/zones/$zone/page_shield/scripts?page=$page"
        $response = Invoke-RestMethod -Uri $uri -Headers $headers
        if (!$response.success) { throw ($response.errors.message -join ', ') }
        foreach ($script in $response.result) {
            $url = $null
            if (![uri]::TryCreate($script.url, [UriKind]::Absolute, [ref]$url)) { continue }
            if ($url.Scheme -notin 'http', 'https') { continue }
            $domain = $url.IdnHost.TrimEnd('.')
            $ours = $owned | Where-Object {
                $domain -eq $_ -or $domain.EndsWith(".$_", [StringComparison]::OrdinalIgnoreCase)
            }
            if ($ours) { continue }
            [pscustomobject]@{ Zone = $zone; Domain = $domain; ScriptId = $script.id }
        }
        $page++
    } while ($page -le $response.result_info.total_pages)
}

$rows | Group-Object Domain | Sort-Object Count -Descending | Select-Object Count, Name
```

The original script filtered the whole URL with a regular expression. A request to `https://outside.example/load.js?site=example.org` would have disappeared from the external list. Parsing the hostname fixes that. The dot before the suffix matters too. We own `cdn.example.org` in this example, while `notexample.org` stays on the list.

The count is the number of returned script records across the zones. It says nothing about execution frequency or whether a script is malicious. To investigate a host, filter `$rows` by domain and look up the script IDs in the relevant zones. Avoid publishing raw URLs because query strings can contain identifiers.
