# When it was cheaper to join résumé data outside SQL Server

We had a large SQL job that prepared résumés for Elasticsearch. A résumé lived in several tables. Search needed one document with the person's specialty, education and work history. The database assembling those documents was also serving the application.

This was the first time I saw how much cheaper it could be to ask a busy database for a few simple result sets and join them on the client side. In this experiment the client was Spark. The difference was noticeable at volume. I don't have timings or CPU measurements from that run, so I can't put a percentage on it.

The question I'd ask again is how much work we can take off the machine that everyone else is waiting for. The export can afford to spend some time on another machine if that keeps the application responsive.

## What we tried in April 2020

The Java project used Spark SQL 2.4.5 and the Microsoft SQL Server JDBC driver. In `EduSort.java` I ran Spark with `master("local")`. The first useful experiment fit on one machine.

I read the tables independently, registered them as temporary views and wrote the joined rows to CSV. Here's a shortened version of the reader. Assume a Spark session called `spark` and a JDBC URL supplied by the environment.

```java
spark.read().format("jdbc")
    .option("url", jdbcUrl)
    .option("driver", "com.microsoft.sqlserver.jdbc.SQLServerDriver")
    .option("dbtable", "Resume")
    .option("partitionColumn", "Id")
    .option("lowerBound", min)
    .option("upperBound", max)
    .option("numPartitions", 10)
    .load()
    .createOrReplaceTempView("Resume");
```

I got the bounds from `SELECT MIN(Id), MAX(Id) FROM Resume`. I repeated the read for `ResumeEducation` with five partitions. Two details are easy to miss.

- The second read partitioned on the education row's own `Id`, yet reused the résumé bounds. If résumé IDs end at a million and most education IDs are above that, the last partition can take most of the rows. Spark uses the bounds to calculate the stride. They don't filter the table. I'd calculate bounds for each table and inspect the row counts per partition.
- Ten partitions didn't mean ten simultaneous reads in local single-thread mode. On a cluster, those tasks can open multiple JDBC connections. Start with a small limit and watch the database before increasing it.

The original query used `CLUSTER BY ResumeId` on both inputs and again on the output. Here is the join with the columns qualified for clarity.

```sql
WITH r AS (
  SELECT Id AS ResumeId, Speciality FROM Resume CLUSTER BY ResumeId
), e AS (
  SELECT ResumeId, Name FROM ResumeEducation CLUSTER BY ResumeId
)
SELECT r.ResumeId, r.Speciality, e.Name
FROM r LEFT JOIN e ON r.ResumeId = e.ResumeId
CLUSTER BY r.ResumeId
```

Spark redistributes rows by the key and sorts within each partition. That doesn't guarantee global order across the CSV files. I'd start a repeat run without the explicit clustering and inspect `explain(true)` for exchanges and sorts. A JDBC partition controls how we fetch rows. It doesn't put all the education rows for a résumé next to their parent.

## Two schools and three jobs

The CSV experiment stopped after the education join. Other sketches in the project explored collecting education and experience into arrays. This is where I'd change the shape of the query.

Take one résumé with two schools and three jobs. Join both child tables directly on résumé ID and the result contains six school–job pairs. Each school appears three times. Collecting those values into arrays after the join preserves the duplicates. Deduplicating by company name could silently remove two real periods of employment at the same company.

For a search document I'd aggregate each child table independently. Here is a reconstruction in Spark SQL. Each child row keeps its own ID, and sorting the collected structs by their leading ID gives reproducible arrays.

```sql
WITH schools AS (
  SELECT ResumeId,
         sort_array(collect_list(named_struct('id', Id, 'school', Name))) AS education
  FROM ResumeEducation
  GROUP BY ResumeId
), jobs AS (
  SELECT ResumeId,
         sort_array(collect_list(named_struct('id', Id, 'company', Company))) AS experience
  FROM ResumeExperience
  GROUP BY ResumeId
)
SELECT r.Id, r.Speciality,
       coalesce(s.education, array()) AS education,
       coalesce(j.experience, array()) AS experience
FROM Resume r
LEFT JOIN schools s ON s.ResumeId = r.Id
LEFT JOIN jobs j ON j.ResumeId = r.Id
```

To replay both queries locally, create these temporary views first. Run each statement separately in a Spark SQL session.

```sql
CREATE OR REPLACE TEMP VIEW Resume AS
SELECT * FROM VALUES (1, 'Engineering'), (2, 'Design') AS t(Id, Speciality);

CREATE OR REPLACE TEMP VIEW ResumeEducation AS
SELECT * FROM VALUES (10, 1, 'North'), (11, 1, 'South') AS t(Id, ResumeId, Name);

CREATE OR REPLACE TEMP VIEW ResumeExperience AS
SELECT * FROM VALUES (20, 1, 'A'), (21, 1, 'B'), (22, 1, 'A') AS t(Id, ResumeId, Company);
```

I ran these queries locally with Spark 4.0.1. The direct three-table join produced six rows for résumé 1. The reconstructed query returned two schools and three jobs, including both stints at A, in one row. Résumé 2 survived with two empty arrays. This checks the shape of the result. It says nothing about the speed of the original JDBC export.

The saved project didn't include an Elasticsearch writer. I'd use the résumé ID as the document ID for retries and handle deletions separately.

## Would I move the join today?

I'd compare three runs on the same snapshot. First run the original SQL export. Then aggregate each child table before joining in SQL Server. Finally read the same narrow columns in bulk and assemble the documents in Spark. That middle run matters. Avoiding the six-row expansion might be enough on its own.

Measure SQL Server CPU, logical reads and application latency during each run alongside bytes transferred, Spark shuffle and spill, and total export time. Check the resulting documents as well. Separate JDBC connections can see different versions of the data while users are editing résumés. For a reproducible full rebuild, read from a consistent snapshot or an immutable staged extract.

For a selective lookup where an index narrows millions of rows to a handful, I'd keep the join in SQL Server. For a full rebuild that already needs most rows, moving the work becomes much more attractive. And if the inputs can arrive in résumé ID order, the [later .NET experiment](../../../2022/10/dotnet-sql-client-side-join/README.md) shows how to do the merge with a small buffer.
