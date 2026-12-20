# Roll back a range of Git commits and retain one change

On a shared branch I wanted a reviewable rollback and one change reapplied. With a clean checkout and a linear history inspect the range first. The left endpoint is excluded.

```bash
git log --oneline 43d2f1b..HEAD
git revert --no-commit 43d2f1b..HEAD
git diff --cached
git commit -m "Restore the state at 43d2f1b"
git cherry-pick --no-commit e7beaf3
git diff --cached -w -- Web.config
git commit -m "Reapply the cache migration"
```

The selected change must work without the intervening commits. Review the full diff without `-w` as well. For merge commits decide which parent to retain before reverting. To reverse the rollback later account for the separately reapplied change.
