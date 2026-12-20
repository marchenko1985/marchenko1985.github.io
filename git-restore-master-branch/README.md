# Prepare a hotfix when master contains unfinished features

Octopus Deploy identified `ffa7b5a` as the production revision. We needed the fix on that code without deploying unfinished work from master. If the pipeline accepts a branch, isolate the fix at the deployed commit.

```bash
git switch -c hotfix/production ffa7b5a
# Edit, test and stage only the fix.
git commit -m "Fix the production issue"
git rev-parse HEAD
```

Deploy the tested revision. Bring the fix back to master with `git cherry-pick <fix-commit>` and test it with the newer changes.

Our original pipeline used master. We saved its head, reverted intervening changes, deployed the hotfix, then reversed both temporary commits and cherry-picked the fix again. The range included a merge. `-m 1` selects the first parent for a merge revert, so inspect its parents before using it. A hotfix branch avoids that sequence.
