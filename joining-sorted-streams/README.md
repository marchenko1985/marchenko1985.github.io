# Assemble two child collections without multiplying rows

I wanted to export a résumé with its city, category, education and work history. A single flat SQL query looks convenient until one person has two schools and three jobs. Joining both collections on the résumé ID produces six rows for that person. Each school appears three times and each job twice. A naive mapper appends duplicates. Deduplicating by display name can silently discard two real jobs with the same title.

## What would actually be cheaper?

For a parent with E schools and J jobs, two independent left joins produce `max(1,E) × max(1,J)` rows. Reading the three tables separately produces `1 + E + J`. At two and three the row counts are identical, but the flat query repeats the parent fields six times. At ten and twenty the counts are 200 versus 31. With one child of each kind the flat query wins on row count.

The original SQLite demos explored how to assemble the result in C#. I found no timings comparing this with an equivalent database query. SQLite ran in-process, so these examples tell us nothing about network latency. For a remote database I would compare bytes, round trips, time to first complete parent, total time and peak memory. Include a database version that aggregates each child collection independently before joining. That avoids the cross product too.

## Two kinds of join in one export

Joiner loaded city and category into dictionaries. Both are small, reused many times and have unique keys. The first prototype also ran parallel readers with concurrent dictionaries and blocking collections. Joy made the data flow easier to follow. It grouped adjacent child records by résumé ID and merged those groups with ordered parents. The smaller author/book tests explored what happens when one side is empty.

```sql
SELECT id, name, city_id, rubric_id FROM resume ORDER BY id;
SELECT resume_id, name FROM education ORDER BY resume_id;
SELECT resume_id, name FROM experience ORDER BY resume_id;
```

Apply the same parent selection to the child queries. For a single page, fetch only the child rows for that page. Add a stable secondary sort key if the order within a collection matters. Check whether indexes can supply the requested order.

Here is the merge reconstructed as a .NET 10 console program. Replace the arrays with streaming readers. Each cursor holds the first row it has yet to consume.

```csharp
var parents = new[] { 1, 2, 3, 4 };
var schools = new[] { (1, "A"), (1, "B"), (3, "C") };
var jobs = new[] { (1, "X"), (1, "Y"), (1, "Z"), (2, "W") };
using var school = schools.AsEnumerable().GetEnumerator();
using var job = jobs.AsEnumerable().GetEnumerator();
bool hasSchool = school.MoveNext(), hasJob = job.MoveNext();
foreach (var id in parents)
{
    var education = ReadGroup(id, school, ref hasSchool);
    var work = ReadGroup(id, job, ref hasJob);
    Console.WriteLine($"{id} [{string.Join(",", education)}] [{string.Join(",", work)}]");
}

static List<string> ReadGroup(int id, IEnumerator<(int Id, string Value)> rows,
                              ref bool ready)
{
    while (ready && rows.Current.Id < id) ready = rows.MoveNext();
    var values = new List<string>();
    while (ready && rows.Current.Id == id)
    {
        values.Add(rows.Current.Value);
        ready = rows.MoveNext();
    }
    return values;
}
```

```text
1 [A,B] [X,Y,Z]
2 [] [W]
3 [C] []
4 [] []
```

When processing parent 2 the school cursor already points at parent 3. Advancing it just because 2 has no school would lose C. Keeping the cursor in place also handles a parent with no children on either side.

The parent keys must be unique and increasing. Both child streams must use the same ordering. With those guarantees each input row is visited once. Only the current groups and the two lookup dictionaries need to stay in memory if the consumer writes each result immediately. LINQ GroupBy over an entire reader would buffer the input.

The prototype used separate connections. Concurrent writes can give those readers different views of the data. If a consistent snapshot matters, use a database-supported shared snapshot, buffer a bounded page inside a suitable transaction, or keep the assembly in one SQL statement. For a selective indexed lookup I would start with SQL.
