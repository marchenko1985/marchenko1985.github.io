# Recover an in-memory player database from snapshots and a log

I wanted to see how little storage machinery a single-process API needed to survive a restart. In [Program.cs](Program.cs) the working set is a `ConcurrentDictionary`. The API can count players at `/players/count` and page through players aged 21 or younger at `/players/young`.

1. Save and remove operations enqueue changes for a background writer. Each line of the log describes one change.
2. At `/players/snapshot` the writer switches to a fresh log. The snapshot goes to `players.<timestamp>.snapping` and gets a `.snapshot` extension when complete.
3. On startup, load the latest completed snapshot and replay logs from **that timestamp inclusive**. Changes can arrive while the snapshot is being written. With no snapshot, replay all logs.

Try restarting with an unfinished `.snapping` file and check that the previous snapshot plus the logs recover the expected IDs. The sample needs a writable, persistent `data` directory. A successful response can precede the disk write, so a crash can still lose acknowledged updates. Concurrent snapshot boundaries and partially written records also need testing. Sharding and mirroring remained ideas.

The original demo executed C# supplied by an HTTP caller. That gave callers the privileges of the server. The revised `/players/demo?maxAge=21` accepts only a typed filter and returns at most 100 rows. [Original project settings](dependencies.txt)

![Original player query experiment before the filter was restricted](demo.png)
