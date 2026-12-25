# Merge three ordered SQL result streams by résumé ID

After [a Spark SQL export](../../../2020/04/spark-resume-joins/README.md) I tried a .NET version. The idea was to avoid multiplying education rows by experience rows in a large join. Read the three tables separately in the same key order.

```text
résumé       1 2 3 4 5
experience     2 2 4 5 5
education    1 2 2   5
```

For résumé 2, consume both experience rows until the next key is 4. Leave 4 buffered. Read education until 5. Now emit résumé 2. For 3, both streams are already ahead, so emit two empty lists. At EOF flush the final group even if one stream ended earlier.

A single merge loop needs only one lookahead per stream plus the current group. Use compatible ordering, consistent snapshots and indexes on the merge keys. Compare the cost of sorting and moving three streams with the [EF Core split query](../as-split-query/README.md).

The [original concurrent prototype](Program.cs) recreates tables in `hello.db`. Use a throwaway directory. It illustrates why I did not generalize it. `ConcurrentDictionary.Keys.LastOrDefault()` cannot tell how far an ordered reader has progressed, independent readers can buffer without bound, and `ReadExperience` checks the education dictionary at EOF. Removing several keys also has no atomic rollback. A sequential merge avoids these races. [Dependencies](dependencies.txt)
