# Count log hits by IP and look up each country once with Node.js

I had a log file and wanted a list of addresses, hit counts and countries. The first experiment opened GeoLite2-Country.mmdb locally with the Node.js `maxmind` package. A single lookup returned `UA`. The more useful version streamed the log and reused the result for repeated addresses.

For a final report we can postpone all lookups until the file closes. A million requests from ten addresses then cost ten lookups. Unlike the [BigQuery version](../../07/maxmind-bigquery/README.md), the MMDB reader handles the network prefixes.

## From one lookup to a file

This reconstruction uses the promise API in place of the old callback. Install `maxmind`, obtain a current GeoLite2 Country database from MaxMind and run `node report.mjs access.log` beside the database.

```js
import { createReadStream } from 'node:fs'
import { createInterface } from 'node:readline'
import { isIP } from 'node:net'
import maxmind from 'maxmind'

const db = await maxmind.open('./GeoLite2-Country.mmdb')
const lines = createInterface({
  input: createReadStream(process.argv[2]), crlfDelay: Infinity
})
const hits = new Map()
let column = 8
for await (const line of lines) {
  const row = line.trim()
  if (row.startsWith('#Fields:')) {
    column = row.split(/\s+/).slice(1).indexOf('c-ip')
    if (column < 0) throw Error('Missing c-ip')
  }
  if (!row || row.startsWith('#')) continue
  const ip = row.split(/\s+/)[column]
  if (ip && isIP(ip)) hits.set(ip, (hits.get(ip) ?? 0) + 1)
}
for (const [ip, count] of hits) {
  const country = db.get(ip)?.country?.iso_code ?? 'Unknown'
  console.log(JSON.stringify({ ip, count, country }))
}
```

The original used the ninth field. That's easy to get wrong when someone changes logging options. The added W3C header check also handles files where the order changes halfway through.

Try a header of `#Fields: c-ip cs-method` followed by two lines of `192.0.2.1 GET`. Expect one row with a count of two and an unknown country for this documentation address. Both a missing record and a record without a country need handling. Memory still grows with the number of distinct address strings.
