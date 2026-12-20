# Find a regression with git bisect and inspect the selected revision

I knew `8660e08` worked and the current checkout showed the problem. Start from a clean working tree and mark both endpoints.

```bash
git bisect start
git bisect bad HEAD
git bisect good 8660e08
```

Repeat the same test at each checkout. Run **one** of `git bisect good`, `git bisect bad` or `git bisect skip` according to the result. The sequence in my original log was specific to that history.

“0 revisions left to test after this” still requires testing the current checkout. Once Git identifies the first bad commit, inspect `git show HEAD` and compare the affected control with `git diff 8660e08 HEAD -- path/to/Step3.ascx`. Save `git bisect log` if needed, then run `git bisect reset` to return to the original branch.
