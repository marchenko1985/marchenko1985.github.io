# Push to GitHub and update a working tree on a home server

I edit on a laptop and serve files from a Mac mini. A second push URL lets me update both copies with `git push origin main`. Fetches still come from GitHub.

On the mini, clone the repository and run this inside the clone on the branch being deployed.

```bash
git config receive.denyCurrentBranch updateInstead
```

Git normally refuses a push to the checked-out branch. With `updateInstead` it updates the files when the index and working tree are clean. Keep generated files outside the checkout or ignore them.

On the laptop, set **both** push URLs. Once an explicit push URL exists, Git stops using the fetch URL as the default push destination. Replace the sample paths and run the setup once.

```bash
git remote set-url --add --push origin https://github.com/mac2000/demo
git remote set-url --add --push origin ssh://mini/~/github.com/mac2000/demo
```

```bash
git remote get-url --push --all origin
git push origin main
```

The pushes are independent. If one fails, fix that checkout and retry. Compare `git rev-parse HEAD` on each machine. Only pushes from a configured clone update the server.

## Optional build hook

On the mini I used an executable `.git/hooks/post-receive` because Homebrew was missing from the hook environment. Receive hooks run inside the Git directory. The original test ran `npm install --quiet --prefix ..` after every push. To narrow that down, read the ref and compare the old and new trees.

```bash
#!/usr/bin/env bash
set -e
eval "$(/opt/homebrew/bin/brew shellenv)"
while read -r old new ref; do
  [[ $ref == refs/heads/main ]] || continue
  git diff --name-only "$old" "$new"
done
```

For an existing branch this gives the files to check before reinstalling dependencies or restarting a service. Handle all-zero revisions separately for branch creation and deletion. Only trusted writers should be able to trigger builds. A failed post-receive hook cannot undo an accepted push.
