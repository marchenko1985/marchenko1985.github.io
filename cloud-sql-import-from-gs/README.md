# Import a CSV from Cloud Storage into Cloud SQL for MySQL

The input was a headerless CSV with user ID, video ID and rating in that order. Create the destination table first.

```sql
SHOW DATABASES;

CREATE DATABASE vacrecom CHARACTER SET utf8 COLLATE utf8_general_ci;

USE vacrecom;

SHOW TABLES;

CREATE TABLE vacrecom (
  uid int not null,
  vid int not null,
  rating float not null
);
```

Grant the Cloud SQL instance service account read access to the source object. The identity running `gcloud` also needs permission to start the import.

```bash
gcloud sql import csv INSTANCE gs://BUCKET/ratings.csv   --database=vacrecom --table=vacrecom --columns=uid,vid,rating
```

For large files add `--async` and check the operation status before comparing row counts. This table has no unique key, so repeating a successful import can duplicate the ratings.
