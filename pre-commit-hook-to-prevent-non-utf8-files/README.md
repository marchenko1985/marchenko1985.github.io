# Reject invalid UTF-8 in staged Markdown files with a Git hook

A pre-commit check should inspect the staged blob. My original hook read the working copy and trusted the encoding guessed by `file`. Partial staging can give the two copies different bytes. This Bash example limits the check to Markdown.

```bash
#!/usr/bin/env bash
set -eu
paths=$(mktemp)
trap 'rm -f "$paths"' EXIT
git diff --cached --name-only --diff-filter=ACMRT -z -- '*.md' > "$paths"
set -o pipefail
result=0
while IFS= read -r -d '' file; do
    if ! git cat-file blob ":$file" | iconv -f UTF-8 -t UTF-8 >/dev/null; then
        printf 'Cannot read staged file as UTF-8: %s\n' "$file" >&2
        result=1
    fi
done < "$paths"
exit "$result"
```

Make the hook executable in the active hooks directory. NUL separators preserve spaces and newlines in paths. Deletions have no new blob to validate. ASCII is valid UTF-8.
