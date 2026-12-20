# Render a SQL hierarchy as a Graphviz PNG in an ASP.NET handler

My `.ashx` handler took an ID and called `spTagMaster_Structure`. The first result set described nodes (`ID`, `Name`) and the second described edges (`ParentID`, `ChildID`). To check the graph independently of ASP.NET, save this as `test.dot`.

```text
digraph G {
	"A"->"B"
	"C"->"A"
	"D"->"C"
	"E"->"C"
	"F"->"D"
}
```

```bash
dot -Tpng test.dot -o test.png
```

Both D and E point to C. My original converter scanned every node for each edge and used names as node identifiers. That merges distinct records with the same label and loses isolated nodes. Emit one declaration per numeric ID with an escaped display label, then connect IDs directly.

I ran Graphviz 2.36 from the handler and returned the resulting bytes as `image/png`. Use a fixed executable path, private per-request files, a timeout and a checked exit code. The `-o` flag avoids a shell redirection. See [returning a PNG on failure](../ashx-png-handle-exception/README.md).
