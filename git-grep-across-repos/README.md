# Search a directory of Git repositories and keep the branch with each hit

When looking for uses of an API across an organization, a path like `src/client.ts:42` is ambiguous. I want the repository and branch too. And if a repository failed to update, I want to know that before concluding nobody uses the API.

My original tool used Octokit to paginate `GET /orgs/{org}/repos`, skipped archived and disabled repositories, then cloned or pulled each checkout. A separate search walked the local directories and used `simple-git` to run an extended regular expression against each one.

## Search without updating the checkouts

Here is a smaller Bash version of the search step. Run it from the parent directory of the clones.

```bash
pattern='LegacyClient|oldEndpoint'
for dir in */; do
  [[ -e "$dir.git" ]] || continue
  branch=$(git -C "$dir" branch --show-current) || {
    echo "Cannot inspect $dir" >&2
    continue
  }
  if [[ -z "$branch" ]]; then
    branch=$(git -C "$dir" rev-parse --short HEAD) || continue
  fi
  printf '\n%s [%s]\n' "$dir" "$branch"
  git -C "$dir" grep -nI -E -e "$pattern" -- || {
    status=$?
    if [[ $status == 1 ]]; then
      echo "No matches"
    else
      echo "Search failed ($status)" >&2
    fi
  }
done
```

The trailing slash in `dir` makes `$dir.git` resolve to the checkout's `.git` directory or worktree pointer file. Use `-F` instead of `-E` for literal strings such as package names containing dots.

By default this searches tracked files in the working tree, including edits. To report a reproducible revision, capture `git rev-parse HEAD` in each repository and pass that commit after the pattern and before `--`. Keep the update log alongside the results. A successful search of a stale checkout is still a stale answer.
