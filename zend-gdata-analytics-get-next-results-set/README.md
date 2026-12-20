# Paging through Google Analytics results with Zend Gdata

The old Analytics feed returned up to 1,000 rows by default. Even raising `max-results` to 10,000 could leave a browser/version report incomplete. Zend Gdata exposed the next page as `getNextFeed()`, saving the caller from calculating `start-index`.

This is a historical ClientLogin example. Google retired that authentication flow and feed. The reusable idea is to process the current page before following its next link.

```php
$email = "LOGIN@gmail.com";
$pass = "PASSWORD";
$siteId = "ga:PROFILE_ID";

$currentDate = date("Y-m-01");
$startDate = date("Y-m-d", strtotime(date("Y-m-d", strtotime($currentDate)) . " -6 month"));
$endDate = date("Y-m-d", strtotime(date("Y-m-d", strtotime($currentDate)) . " -0 month"));

require_once("Zend/Loader.php");
Zend_Loader::loadClass('Zend_Gdata');
Zend_Loader::loadClass('Zend_Gdata_Query');
Zend_Loader::loadClass('Zend_Gdata_ClientLogin');

$client = Zend_Gdata_ClientLogin::getHttpClient($email, $pass, "analytics");
$gdClient = new Zend_Gdata($client);

$reportURL = "https://www.google.com/analytics/feeds/data" .
    "?start-date=" . $startDate .
    "&end-date=" . $endDate .
    "&dimensions=ga:month,ga:browser,ga:browserVersion" .
    "&metrics=ga:pageviews" .
    "&sort=ga:month" .
    //"&max-results=8" .
    "&filters=ga:browser%3D%3DFirefox,ga:browser%3D%3DOpera,ga:browser%3D%3DChrome,ga:browser%3D%3DInternet%20Explorer" .
    "&ids=" . $siteId;

$results = $gdClient->getFeed($reportURL);
while($results != null) {
    echo count($results).'<br />';
    if (!$results->getLink('next')) {
        break;
    }
    $results = $results->getNextFeed();
}
```

Setting `max-results` to 8 was a quick way to exercise pagination with a small report. The initial loop caught every exception and treated it as the end of the feed. Checking for a next link separately lets a failed request surface instead of silently truncating the report.
