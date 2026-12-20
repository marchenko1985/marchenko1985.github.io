# Export Octopus deployment history from the XML reporting endpoint

The reporting endpoint gave me deployment history beyond what I could see in the retained release list. Check the earliest and latest returned dates before treating it as a complete audit. Separate release retention, reporting retention and the permissions of the API identity.

```powershell
$uri = "$($env:OCTOPUS_URL.TrimEnd('/'))/api/reporting/deployments/xml"
$response = Invoke-WebRequest -Uri $uri -Headers @{ 'X-Octopus-ApiKey' = $env:OCTOPUS_API_KEY }
[xml]$report = $response.Content.TrimStart([char]0xFEFF)
$rows = @($report.SelectNodes('/Deployments/Deployment'))
if (!$rows.Count) { throw 'No deployments found. Check the reporting scope and XML format.' }
$rows | Export-Csv ./octopus.csv -NoTypeInformation -Encoding utf8 -NoClobber
(Import-Csv ./octopus.csv | Measure-Object).Count
```

The original removed the first character unconditionally. Strip only a leading byte order mark or the opening XML bracket may disappear. Count parsed CSV records since quoted fields can contain newlines. Keep the report private.
