# Stream IIS logs from Windows Server to BigQuery

In 2017 we ran IIS on premises. When someone reported intermittent errors, I wanted to ask which server handled the failing requests and whether the same URL worked on the other machines. With [Log Parser](/iis-log-parser/) I could query a file. The experiment was to keep the requests from all the servers in one place so the next investigation could start with SQL.

## Follow a request through the collector

The Logstash configurations and the Python App Engine handlers show the intended path. Logstash parsed a W3C line and posted an event over HTTP. An App Engine handler put the request body into a task queue. A worker decoded the JSON, ordered the values by the BigQuery table schema and attempted a streaming insert.

There are two details I'd check before trying to run the old code again.

* One Logstash configuration posted to `/collect`. The Python app registered `/bq-streamer` for intake and `/bq-task` for the worker. The saved versions need a route change or a forwarding rule. I couldn't establish which combination ran together.
* The worker logged insert errors returned by BigQuery. A successful HTTP response from the collector only tells us about queueing. Even an empty queue can hide rejected rows if the worker logs an error and returns success.

## Make a line you can follow all the way to SQL

Here is a reduced synthetic W3C file. The original Grok pattern expected a particular field order and dropped lines starting with `#`. Check the header on **each** server before discarding it. Swapping two numeric fields can produce perfectly valid but meaningless numbers.

```text
#Fields: date time s-computername cs-method cs-uri-stem sc-status sc-substatus sc-win32-status time-taken
2017-06-23 02:48:05 WEB01 GET /jobs/123 500 0 0 842
2017-06-23 02:48:06 WEB02 GET /jobs/456 200 0 0 51
```

This Python reconstruction makes the header explicit. Run it with the sample saved as `iis.log`. It prints only the fields needed for this investigation. The original configurations also processed user agents, query strings and GeoIP data.

```python
import json
import re
from datetime import datetime, timezone

fields = None
with open("iis.log", encoding="utf-8-sig") as lines:
    for line in lines:
        if line.startswith("#Fields:"):
            fields = line.split()[1:]
            continue
        if line.startswith("#") or not line.strip():
            continue
        if fields is None:
            raise ValueError("Missing W3C header")
        row = dict(zip(fields, line.split(), strict=True))  # Python 3.10+
        dt = datetime.fromisoformat(row["date"] + "T" + row["time"])
        event = {
            "ts": int(dt.replace(tzinfo=timezone.utc).timestamp()),
            "server": row["s-computername"],
            "method": row["cs-method"],
            "mask": re.sub(r"[0-9]+", "0", row["cs-uri-stem"]),
        }
        for key in ("sc-status", "sc-substatus", "sc-win32-status", "time-taken"):
            event[key.replace("-", "_")] = None if row[key] == "-" else int(row[key])
        print(json.dumps(event))
```

The little trick worth keeping from Logstash was to copy the URI stem to `mask` and replace runs of digits with zero. Both requests now land under `/jobs/0`. That also merges `/v1` and `/v2`, so I'd restrict the replacement to known ID segments if the API is versioned. Masking digits alone doesn't remove personal data from paths.

## Did one server account for the errors?

Use integer columns for the epoch seconds, status fields and duration in milliseconds. The remaining columns are strings. For a replay, load the two JSON lines into a scratch table and run this GoogleSQL query.

```sql
SELECT
  TIMESTAMP_TRUNC(TIMESTAMP_SECONDS(ts), MINUTE) AS minute_utc,
  server, method, mask,
  COUNT(*) AS requests,
  COUNTIF(sc_status BETWEEN 500 AND 599) AS errors,
  MAX(time_taken) AS max_ms
FROM `demo.iis.requests`
WHERE ts >= UNIX_SECONDS(TIMESTAMP '2017-06-23 02:48:00 UTC')
  AND ts <  UNIX_SECONDS(TIMESTAMP '2017-06-23 02:49:00 UTC')
GROUP BY minute_utc, server, method, mask
ORDER BY errors DESC, server
```

Expect one failure on WEB01 at 842 ms and one success on WEB02 at 51 ms. Both belong to the same minute even if we replay the file years later. That's why Logstash parsed the IIS timestamp as UTC before converting it to seconds. These two rows tell us where to look next. They don't establish that WEB01 was faulty. The requests involved different jobs. Drill into the substatus and Windows status and compare equivalent requests before drawing that conclusion.

## Replay a file before trusting a live feed

The C# LogParser project was a useful independent check. It read a file into a BlockingCollection, used parallel workers for parsing and local MaxMind country and ASN lookups, then drained a second queue to CSV. It reported total and matched lines. That's a different program from the earlier [C# wrapper around LogParser.dll](/c-logparser/). The [BigQuery range joins](/maxmind-bigquery/) offer another place to do enrichment.

For a replay I'd count data lines separately from headers, then reconcile parsed, rejected and stored rows. Deliberately send a malformed line and simulate a retry after a successful insert. Preserve a stable event identity across retries, for example the source server, rotated file identity and byte offset. A new UUID on every attempt can't identify a replay. Keep permanent schema errors for inspection and retry transient failures. The archive didn't establish lossless delivery or a measured throughput.

## Was the server busy when the requests failed?

We also wanted Windows Performance Monitor samples in BigQuery. The surviving PowerShell experiment starts at the reporting end. It queried one daily partition of `perfmon` and targeted a matching partition such as `perfmon_min$20170907`. I found the minute summary and a CSV load experiment. The scripts don't establish how live samples reached the raw table.

Each sample had a timestamp, server, category, counter, instance and value. Keeping the instance matters. Averaging a processor's `_Total` together with its individual cores counts the same work twice.

Here's how I'd line up the IIS example above with one PerfMon series. Supply `@start` and `@stop` as UTC timestamp parameters on minute boundaries. The example assumes the two sources use the same server names and that the metric timestamps are already in UTC.

```sql
WITH traffic AS (
  SELECT TIMESTAMP_TRUNC(TIMESTAMP_SECONDS(ts), MINUTE) AS minute_utc,
         server, COUNT(*) AS requests,
         COUNTIF(sc_status BETWEEN 500 AND 599) AS errors
  FROM `demo.iis.requests`
  WHERE ts >= UNIX_SECONDS(@start) AND ts < UNIX_SECONDS(@stop)
  GROUP BY minute_utc, server
), cpu AS (
  SELECT TIMESTAMP_TRUNC(date, MINUTE) AS minute_utc,
         servername AS server, COUNT(value) AS samples,
         AVG(value) AS avg_cpu, MAX(value) AS peak_cpu
  FROM `demo.data.perfmon`
  WHERE date >= @start AND date < @stop
    AND category = 'Processor' AND counter = '% Processor Time'
    AND instance = '_Total'
  GROUP BY minute_utc, server
)
SELECT *
FROM traffic LEFT JOIN cpu USING (minute_utc, server)
ORDER BY minute_utc, server
```

Aggregate each side first. Two requests and twelve CPU samples in one minute would otherwise give 24 joined rows. A missing sample should leave CPU unknown. The left join keeps the requests visible even if the collector went quiet.

The archived query also computed minimum, sum and count. For CPU percentages I'd keep the peak, average and sample count. Summing percentages depends on the sampling frequency. The original `LIMIT 100` was useful for inspection but would truncate a daily summary. Its `_PARTITIONTIME` filter selected the ingestion day, so a sample collected just before midnight and loaded just after could be missing. If pruning partitions, include the expected late arrivals and still filter by sample time.
