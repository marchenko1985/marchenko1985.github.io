# Use a live event stream as a database write workload

I wanted continuous inserts while experimenting with replication and sharding. In 2014 the Twitter sample stream gave me roughly a tweet per second or more. I tried Tweetinvi in C# and a PHP streaming callback. The C# handler printed tweet text and the PHP callback decoded a JSON record. Neither snippet actually wrote to the database.

The reusable part is the boundary between the stream and the database. Keep an event ID, arrival timestamp and payload size. Count accepted events separately from committed rows so reconnects, retries and database lag are visible.

For a repeatable comparison, record timings and replay synthetic payloads with the same size distribution. The old sample stream and client authentication examples are obsolete. Public posts can contain personal data.
