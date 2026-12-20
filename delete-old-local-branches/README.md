# Prune stale Git remote-tracking branches

Preview which remote-tracking references Git would remove after branches were deleted from `origin`. With the usual fetch configuration, local branches remain intact.

```bash
git remote prune --dry-run origin
```

Apply the same cleanup without fetching new branches.

```bash
git remote prune origin
```
