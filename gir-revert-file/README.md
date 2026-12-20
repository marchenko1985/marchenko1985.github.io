# Restore just the project files from before a Git commit

I suspected edits to two `.csproj` files broke a build. I wanted to keep the other changes. Start with a clean working tree and compare those paths against the first parent.

```bash
git diff 9657173f8~1 9657173f8 -- file1.csproj file2.csproj
git restore --source=9657173f8~1 --staged --worktree -- file1.csproj file2.csproj
git diff --cached
```

The old `git checkout 9657173f8~1 -- file1.csproj file2.csproj` also updated both index and working tree. This restores entire snapshots and removes later edits. Use `git restore --patch` for selected hunks. [Discussion](https://stackoverflow.com/questions/215718/)
