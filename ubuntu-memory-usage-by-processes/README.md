# Sort Linux processes by memory usage with ps

To see individual processes with the largest resident sets first, use the procps version of `ps` on Ubuntu.

```bash
ps -eo pid,pmem,rss,comm --sort=-rss
```

`rss` is in KiB and includes shared pages. My original pipeline answered a different question. It counted how many processes with the same command had the same displayed memory percentage.

```bash
ps aux | awk 'NR > 1 {print $4"\t"$11}' | sort | uniq -c | awk '{print $2" "$1" "$3}' | sort -nr
```

The columns are percentage, count and command. A command can appear on multiple lines because `uniq` groups by both percentage and command. Adding RSS across processes can count shared memory more than once.
