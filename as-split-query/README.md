# Measure the cost of sibling collections with EF Core AsSplitQuery

For 10,000 résumés I projected education names and job titles. With a single query, a résumé with four education rows and five jobs yields 20 joined rows. The split query reads one parent and nine children. EF Core assembles the collections using the IDs.

```csharp
var rows = await resumes.OrderBy(r => r.Id).Take(10000)
    .AsSplitQuery()
    .Select(r => new {
        r.Speciality,
        Educations = r.ResumeEducations.Select(e => e.Name),
        Experiences = r.ResumeExperiences.Select(e => e.Position)
    }).ToListAsync();
```

I removed `AsSplitQuery()` for the baseline. Here are the SQL Server client statistics for the [two SQL shapes](queries.sql).

| Counter | Single | Split |
| --- | ---: | ---: |
| SelectCount | 1 | 3 |
| SelectRows | 153,288 | 87,633 |
| BytesReceived | 18,238,809 | 3,324,158 |
| BytesSent | 821 | 1,313 |
| ExecutionTime (ms) | 17,201 | 1,661 |
| NetworkServerTime (ms) | 60 | 282 |

The split version received about 82% fewer bytes. Command logs alone suggested the opposite choice at 83 ms versus 130, 72 and 105 ms. Those timings do not capture the full cost of reading and assembling the results. The client counters also differ from a wall-clock benchmark.

Use a unique ordering with `Take` so the queries select the same parents. Extra round trips can dominate on a slow link and concurrent writes can change the data between reads. Measure with representative collection sizes and the isolation level you need.
