# Join IPv4 logs to MaxMind country and ASN ranges in BigQuery

GeoLite2 country and autonomous system CSV files can describe the same IP with different prefixes. Load the IPv4 blocks into separate staging tables, keep the `network` column as a string, and join the log address to each range independently. Join country labels by `geoname_id` and locale.

My original query counted usable hosts. A database lookup needs the whole CIDR block, including both endpoints. For a canonical network address and prefix length `p` the last address is `first + 2^(32-p) - 1`. A `/32` matches one address and a `/31` matches two.

```sql
CREATE TEMP FUNCTION ip4(ip STRING) AS (NET.IPV4_TO_INT64(NET.IP_FROM_STRING(ip)));
CREATE TEMP FUNCTION first_ip(cidr STRING) AS (ip4(SPLIT(cidr, '/')[OFFSET(0)]));
CREATE TEMP FUNCTION last_ip(cidr STRING) AS (
  first_ip(cidr) + (1 << (32 - CAST(SPLIT(cidr, '/')[OFFSET(1)] AS INT64))) - 1
);

SELECT l.*, loc.country_name, a.autonomous_system_organization
FROM data.log AS l
LEFT JOIN data.country_ipv4 AS c
  ON ip4(l.ip) BETWEEN first_ip(c.network) AND last_ip(c.network)
LEFT JOIN data.locations AS loc
  ON c.geoname_id = loc.geoname_id AND loc.locale_code = 'en'
LEFT JOIN data.asn_ipv4 AS a
  ON ip4(l.ip) BETWEEN first_ip(a.network) AND last_ip(a.network);
```

This assumes valid IPv4 input and one snapshot per dataset. For repeated queries materialize the integer bounds. I used the first octet to narrow the join. Compute it with `DIV(ip_number, 16777216)` because a floating-point cast can round up. That equality shortcut only works when a range fits entirely within one `/8`.
