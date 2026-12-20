# Import the MaxMind World Cities CSV into MySQL without losing accents or nulls

The historical World Cities file was over 140 MB. My import hit three separate issues.

- `ERROR 1366 ... Incorrect string value: '\xE0s' for column 'AccentCity'` came from the source encoding. `CHARACTER SET latin1` matched this file.
- `ERROR 1406 ... Data too long` came from reading the header as data. Skip the first line.
- A blank population means unknown. Read it into a variable and convert an empty string to SQL `NULL`.

Use a fresh schema and an input location readable by the MySQL server and allowed by `secure_file_priv`.

```sql
-- import.sql
CREATE TABLE Cities (
    Country VARCHAR(2),
    City VARCHAR(100),
    AccentCity VARCHAR(100),
    Region VARCHAR(2),
    Population INT UNSIGNED NULL DEFAULT NULL,
    Latitude FLOAT,
    Longitude FLOAT
);

LOAD DATA INFILE '/var/lib/mysql-files/worldcitiespop.txt' INTO TABLE Cities
    CHARACTER SET latin1
    FIELDS TERMINATED BY ',' ENCLOSED BY '' LINES TERMINATED BY '\n'
    IGNORE 1 LINES
    (@Country, @City, @AccentCity, @Region, @Population, @Latitude, @Longitude)
SET Country = @Country, City = @City, AccentCity = @AccentCity, Region = @Region,
Population = CASE WHEN @Population = '' THEN NULL ELSE @Population END,
Latitude = @Latitude,
Longitude = @Longitude
;
```

## Results from that file

| Count | Rows |
|---|---:|
| Cities | 3,173,958 |
| Distinct countries | 234 |
| Distinct country and city pairs | 2,611,446 |
| Rows with a population | 47,980 |

The Ukraine rows for `Kiev` and `Kyiv` both had region 12 and coordinates 50.4333, 30.5167. Only the first recorded a population (2,514,227). Spelling alone was a poor location identifier.

I used a named MySQL login path to avoid passwords on the command line.

```bash
mysql --login-path=local maxmind < import.sql
```
