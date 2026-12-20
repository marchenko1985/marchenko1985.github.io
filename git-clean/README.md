# Preview and remove ignored build output with git clean

Uppercase `-X` limits cleanup to ignored paths. Lowercase `-x` also includes ordinary untracked files. I wanted to remove generated directories across a large checkout. Start with a narrow path and a dry run.

```bash
git clean -ndX -- src/
# Only if every listed path is disposable
git clean -fdX -- src/
```

`-d` includes directories. Check for ignored local settings, credentials and data before using `-f`. Git cannot restore untracked files. Avoid the old shortcut of initializing a repository over the entire desktop.
