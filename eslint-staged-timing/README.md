# Is the slow part of a pre-commit hook ESLint or how we start it?

The workspace experiments tried one ESLint process per file, ten processes at a time and one invocation for the whole staged set. Each new process can load the same plugins, TypeScript project and import graph again. I wanted to separate that cost from the work of an individual rule.

## Keep the file list fixed

Run this Bash snippet at the repository root. It selects the destination names of staged changes and skips deleted files. The NUL delimiters preserve spaces in paths.

```bash
files=()
while IFS= read -r -d '' file; do
    case "$file" in
        *.ts|*.tsx|*.js|*.jsx) files+=("$file") ;;
    esac
done < <(git diff --cached --name-only --diff-filter=ACMR -z)

if (( ${#files[@]} )); then
    lint=./node_modules/.bin/eslint
    time "$lint" -- "${files[@]}"
    time for file in "${files[@]}"; do "$lint" -- "$file"; done
    TIMING=all "$lint" -- "${files[@]}"
fi
```

Use this for diagnosis in a clean working tree. Git supplies staged **names**, but ESLint opens the current files. With partially staged changes the bytes can differ. A hook that must validate the exact index needs a staged-file runner that handles unstaged changes. The diagnostic loop also doesn't aggregate exit codes for a hook.

## Read the two clocks separately

The 2023 rule reports included these rows from different file sets.

| Rule | Time in ms | Share of rule time |
|---|---:|---:|
| import/no-deprecated | 1796.140 | 27.8% |
| import/no-deprecated | 2868.543 | 2.8% |
| import/no-deprecated | 6157.907 | 37.6% |

The second run spent more time in the rule than the first even though the percentage shrank. Those percentages describe the rule table. They don't include every cost visible to the person waiting for Git.

I would repeat the same file set in both orders, then try a local run with `--rule 'import/no-deprecated: off'` to isolate the effect. A rule can pay for initializing a cache that another rule will need anyway. Check the elapsed time again before changing project policy. The archive didn't retain a controlled comparison of all three launch strategies.
