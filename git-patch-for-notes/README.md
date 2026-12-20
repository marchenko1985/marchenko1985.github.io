# Save just the changes from an experiment as a Git patch

I wanted to keep a Laravel authentication experiment without archiving a whole generated project. The original patch changed eight files, including migrations, seed data, routes, tests and views. The useful starting point is a known clean scaffold.

Record the framework version and baseline commit. On a branch with the experiment committed, export the changes relative to that baseline. Review the patch for credentials or generated files before saving it.

```bash
base=$(git rev-parse master)
git format-patch --stdout "$base"..HEAD > ../auth.patch
```

Here `master` must still point at the baseline. Substitute the recorded commit if it moved. My earlier command ignored all whitespace, which can discard meaningful edits.

In a clean checkout of the same baseline, use `git am ../auth.patch` to replay commits. For just the working-tree changes from a single patch, check applicability first.

```bash
git apply --check ../auth.patch
git apply ../auth.patch
```

A successful application verifies context lines. It cannot recreate the original dependencies or database. Save those assumptions with the patch.
