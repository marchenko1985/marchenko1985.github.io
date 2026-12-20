# Compare a Go directory walk with Git ignore rules

While investigating [TruffleHog issue 865](https://github.com/trufflesecurity/trufflehog/issues/865), I tried walking up to the nearest `.gitignore` with `github.com/sabhiram/go-gitignore`. Matching absolute filenames against one file misses inherited rules, nested overrides and negations.

```bash
git check-ignore -v --no-index -- src/build/output.txt
git ls-files --cached --others --exclude-standard -z
```

The first command explains which pattern would apply even to a tracked file. The second lists tracked files plus untracked files Git would normally offer to add. Consume the NUL-separated names in Go with `bytes.Split` and skip the trailing empty field. A tracked file stays in this list even if a later ignore rule matches. [Original Go dependencies](dependencies.txt)
