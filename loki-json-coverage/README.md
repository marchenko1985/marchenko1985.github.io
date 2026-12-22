# Which applications still write mostly plain text to Loki?

I wanted a short list of apps to move to structured logging. The original PowerShell script flagged an app if it had at least five observations and more JSON parser failures than successes. Reading it again, I found a counting mistake.

Loki returns a label set in `stream` and timestamp/message pairs in `values`. I expanded `stream` and counted the resulting objects. One noisy pod with 100 failures and five quiet pods with one success each would look like one failure against five successes. The actual ratio is 100 to 5.

## Count the entries in each stream

Run a log query over a fixed window. Keep the parser failures in the result. A filter like `| __error__=""` would throw away exactly the lines we want to measure.

```powershell
$query = [uri]::EscapeDataString('{namespace="demo"} | json')
$base = 'http://localhost:3100/loki/api/v1/query_range'
$reply = Invoke-RestMethod "${base}?query=$query&since=1h&limit=5000"
```

The following assumes each stream carries an `app` label. Use the label your collector actually sets. The code counts JSON parser failures separately from other pipeline errors.

```powershell
$counts = @{}
foreach ($result in $reply.data.result) {
    $app = $result.stream.app
    if (!$app) { continue }
    if (!$counts.ContainsKey($app)) {
        $counts[$app] = [pscustomobject]@{ App = $app; Parsed = 0; Failed = 0 }
    }
    $n = $result.values.Count
    $errorLabel = $result.stream.__error__
    if ($errorLabel -eq 'JSONParserErr') {
        $counts[$app].Failed += $n
    } elseif (!$errorLabel) {
        $counts[$app].Parsed += $n
    }
}
$counts.Values | Where-Object {
    ($_.Parsed + $_.Failed) -ge 5 -and $_.Failed -gt $_.Parsed
} | Sort-Object Failed -Descending
```

The limit applies across the query. A busy service can occupy the whole sample. For a fairer inventory I would query each app separately over the same explicit start and end times and subdivide windows that hit the limit.

A parser failure alone doesn't prove that the application writes plain text. Check a few lines for container prefixes, truncated messages or stack traces split across lines before changing the logger. If the collector stores a JSON envelope, check whether the application message inside it is structured too.
