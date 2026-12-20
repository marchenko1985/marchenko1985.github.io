# Recovering a deleted file from Git without reverting the whole commit

Find the commit that deleted the file, then restore the file from its parent. The deletion commit itself no longer contains the file.

If you only remember the filename, search deleted paths across refs from the repository root.

```bash
git log --all --diff-filter=D --name-only --format= | grep -F 'SocialNetworkLogin.ascx.en.resx'
```

Once you know the path, narrow the history to that file.

```bash
path=Rabota2.WebUI/Controls/Service/App_LocalResources/SocialNetworkLogin.ascx.en.resx
git log --all --full-history --no-merges --diff-filter=D --oneline -- "$path"
```

In the original case the deletion commit was `4a23be7`. Substitute your own hash. Inspect the file before restoring it, especially if the path has since been reused.

```bash
deleted=4a23be7
git show "${deleted}^:$path"
git status --short -- "$path"
```

If the path is still absent, restore just the working copy and review it before staging.

```bash
git restore --source="${deleted}^" --worktree -- "$path"
git status --short -- "$path"
```

The 2018 command was `git checkout "${deleted}^" -- "$path"`. That also stages the restored file. The `git restore` version requires Git 2.23 or later.

The search above skips merges. If the file disappeared during a merge, inspect each parent with `git show -m --name-status` and choose the parent that still has the file.
