# Finding the first commit in a Git repository

To find where the current branch's history starts, ask Git for commits with no parents.

```bash
git rev-list --max-parents=0 HEAD
```

For a readable list with dates and subjects, use:

```bash
git log --max-parents=0 --format='%h %as %s' HEAD
```

The original shortcut, `git log --reverse | head -n 5`, showed the first few lines of one log entry. A repository can have several roots after merging unrelated histories. Use `--all` in place of `HEAD` to include roots reachable only from other refs.

In a shallow clone, Git treats the history boundary as a root. Check `git rev-parse --is-shallow-repository` before relying on the result.
