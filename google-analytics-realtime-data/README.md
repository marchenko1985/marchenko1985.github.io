# Read the active visitor count from Universal Analytics in PHP

I wanted one number for a live monitor. The old Analytics v3 Real Time Reporting API returned the metric in the first column of the first row. My sample returned `2356`.

The service account needed read access to the Analytics view in addition to the API being enabled in Google’s developer console. After configuring the [Google PHP client](https://packagist.org/packages/google/apiclient) with the read-only Analytics scope, the query was

```php
$results = $service->data_realtime->get(
    'ga:VIEW_ID', 'rt:activeVisitors', ['fields' => 'rows']
);
if (isset($results->rows[0][0])) {
    echo (int) $results->rows[0][0], PHP_EOL;
}
```

An absent row and an API error need separate handling from a measured zero. Universal Analytics has retired. For GA4, use [runRealtimeReport](https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/properties/runRealtimeReport) with the property ID and `activeUsers`. The two counters have different definitions.
