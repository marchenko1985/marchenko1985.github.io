# Reading browser versions and page views from the Zend GData feed

The legacy Google Analytics query grouped page views by browser and version, filtered to four browser families and sorted by descending page views. Both dates were inclusive, so the sample includes November 1 as well as October 2010.

This code documents the old feed format. ClientLogin and this Google Analytics endpoint have been retired. The indices in `extensionElements` depend on requesting the two dimensions before the metric.

```php
<?php

$email = "LOGIN@gmail.com";
$pass = "PASSWORD";
$siteId = "ga:PROFILE_ID";

require_once("Zend/Loader.php");
Zend_Loader::loadClass('Zend_Gdata');
Zend_Loader::loadClass('Zend_Gdata_Query');
Zend_Loader::loadClass('Zend_Gdata_ClientLogin');

$client = Zend_Gdata_ClientLogin::getHttpClient($email, $pass, "analytics");
$gdClient = new Zend_Gdata($client);

try {
    $reportURL = "https://www.google.com/analytics/feeds/data" .
        "?start-date=2010-10-01" .
        "&end-date=2010-11-01" .
        "&dimensions=ga:browser,ga:browserVersion" .
        "&metrics=ga:pageviews" .
        "&sort=-ga:pageviews" .
        //"&max-results=10" .
        "&filters=ga:browser%3D%3DFirefox,ga:browser%3D%3DOpera,ga:browser%3D%3DChrome,ga:browser%3D%3DInternet%20Explorer" .
        "&ids=" . $siteId;

    $results = $gdClient->getFeed($reportURL);

    $data = array();

    foreach($results as $result) {
        $data[] = array(
            'browser' => $result->extensionElements[0]->extensionAttributes['value']['value'],
            'browserVersion' => $result->extensionElements[1]->extensionAttributes['value']['value'],
            'pageViews' => $result->extensionElements[2]->extensionAttributes['value']['value'],
        );
    }

    var_dump($data);
}
catch (Zend_Exception $e) {
    throw new RuntimeException('Analytics request failed', 0, $e);
}
```

The example processes only the first page. See [following the next feed link](../zend-gdata-analytics-get-next-results-set/README.md) for larger reports.
