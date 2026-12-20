# Prune stale Git remote-tracking branches

Preview which remote-tracking references Git would remove after branches were deleted from `origin`. With the usual fetch configuration, local branches remain intact.

```bash
git remote prune --dry-run origin
```

Apply the same cleanup without fetching new branches.

```bash
git remote prune origin
```

Use `git branch -vv` afterward to see which local branches still track an upstream marked `gone`. Check for unpublished commits before deleting a local branch.
