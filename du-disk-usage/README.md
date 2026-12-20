# Show disk usage one directory level at a time

With GNU `du` include the current directory total and each immediate subdirectory. Sort human-readable sizes largest first.

```bash
du -h --max-depth=1 . | sort -hr
```

Use `-d 5` for a deeper search. To hide permission errors use `2>/dev/null` in Bash or `2>nul` in Windows CMD. Hidden errors can leave totals incomplete.
