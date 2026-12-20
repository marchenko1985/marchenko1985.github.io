# Read the top pages by Google Search clicks with Node.js

Enable the [Search Console API](https://console.cloud.google.com/apis/library/searchconsole.googleapis.com) and grant the service account access to the exact Search Console property. These are separate steps. Install `googleapis` and use Application Default Credentials. For a local service account file set `GOOGLE_APPLICATION_CREDENTIALS` to a private path.

The [Search Analytics query](https://developers.google.com/webmaster-tools/v1/searchanalytics/query) groups results by page. Pass inclusive Pacific calendar dates within the available history. The original code subtracted eight days and one day from today, which spans eight dates, and converted them using UTC.

```js
const { google } = require('googleapis')

async function topPages(siteUrl, startDate, endDate) {
  const auth = new google.auth.GoogleAuth({
    scopes: ['https://www.googleapis.com/auth/webmasters.readonly']
  })
  const api = google.searchconsole({version: 'v1', auth})
  const { data } = await api.searchanalytics.query({
    siteUrl,
    requestBody: { startDate, endDate, dimensions: ['page'], rowLimit: 5 }
  })
  return data.rows || []
}

topPages(...process.argv.slice(2)).then(console.table).catch(error => {
  console.error(error.message)
  process.exitCode = 1
})
```

Save as `demo.js` and run `node demo.js https://marchenko1985.github.io/ START_DATE END_DATE` with dates in `YYYY-MM-DD` format. Use the property exactly as returned by `sites.list`. A domain property uses `sc-domain:example.org`.

## Archived sample

The old note said ten results but requested five. Its saved response contained the following rows. The sample has no fixed query dates, so it cannot establish when a domain migration affected search.

```json
[
  {
    "keys": ["https://marchenko1985.github.io/kafka-command-line-tools/"],
    "clicks": 44,
    "impressions": 1607,
    "ctr": 0.027380211574362167,
    "position": 25.266957062850032
  },
  {
    "keys": ["https://marchenko1985.github.io/wordpress-custom-database-table-example-full/"],
    "clicks": 37,
    "impressions": 958,
    "ctr": 0.038622129436325675,
    "position": 19.04801670146138
  },
  {
    "keys": ["https://marchenko1985.github.io/c-custom-app-config-sections/"],
    "clicks": 33,
    "impressions": 804,
    "ctr": 0.041044776119402986,
    "position": 13.894278606965175
  },
  {
    "keys": ["https://marchenko1985.github.io/rabbitmq-python-example/"],
    "clicks": 33,
    "impressions": 1121,
    "ctr": 0.029438001784121322,
    "position": 11.581623550401428
  },
  {
    "keys": ["https://marchenko1985.github.io/docker-localhost-ssl/"],
    "clicks": 32,
    "impressions": 643,
    "ctr": 0.049766718506998445,
    "position": 20.94090202177294
  }
]
```

These are pages with search activity, sorted by clicks. This endpoint cannot tell whether a missing page is indexed. Check URL Inspection separately.
