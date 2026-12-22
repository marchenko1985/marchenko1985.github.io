# Make owners fix old ESLint suppressions as they touch files

Blocking new disable comments would have left every existing exception in place forever. I wanted to remove them gradually, without asking someone fixing a typo in another team's file to take on that team's backlog.

The September 2022 Bash check took the pull request author's login, the changed TypeScript paths and .github/CODEOWNERS. The important decision was **when to check the whole file and when to check only added lines**.

| Changed .ts file | Author owns it | Someone else owns it | No owner |
| --- | --- | --- | --- |
| No suppressions remain | Pass | Pass | Pass |
| Only old suppressions remain | Fail | Warn | Fail |
| An added line contains a suppression | Fail | Fail | Fail |

Suppose Alice owns invoice.ts and it contains this line.

```typescript
// eslint-disable-next-line @typescript-eslint/no-explicit-any
function total(invoice: any) { return invoice.amount }
```

Bob changes the rounding logic and leaves the comment alone. He gets a warning. If he adds another disable comment, the build fails even if he removed one elsewhere. When Alice touches this file, she has to fix **all** remaining exceptions. For this small example she could replace the function and comment with the following.

```typescript
function total(invoice: { amount: number }) { return invoice.amount }
```

Untouched files can carry debt indefinitely. Unowned files follow the strict rule so they still get cleaned up.

## Rebuild the check

This Python reconstruction takes a repository-relative path, a trusted author login and the resolved set of owners for that path. Run it in a checkout of the proposed commit with the target branch fetched. The three dots compare HEAD to the common ancestor with the target branch.

```python
import re
from subprocess import check_output

directive = re.compile(rb'eslint-disable|@ts-ignore')

def check(path, author, owners, base='origin/master'):
    if not author:
        raise ValueError('missing author login')
    current = check_output(['git', 'show', 'HEAD:' + path])
    if not directive.search(current):
        return 'pass'
    if not owners or author in owners:
        return 'fail'

    patch = check_output(['git', '--literal-pathspecs', 'diff', '--no-color',
                          '--no-ext-diff', '--no-textconv', '--unified=0',
                          base + '...HEAD', '--', path])
    in_hunk = False
    for line in patch.splitlines():
        if line.startswith(b'@@ '):
            in_hunk = True
        elif in_hunk and line.startswith(b'+') and directive.search(line):
            return 'fail'
    return 'warn'
```

For example, run this from the repository root for a file owned by Alice.

```python
print(check('invoice.ts', 'bob', {'alice'}))
```

For CI, enumerate changed files with `git diff --name-only -z --diff-filter=ACMR origin/master...HEAD`. Split on NUL, keep the .ts paths and fail the job if any call returns fail. The original skipped a few project-specific paths and passed when the author was missing. I would make missing identity a configuration error today.

Use the [base branch's CODEOWNERS rules](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners), take the last matching pattern and resolve team membership before comparing normalized logins. An explicitly ownerless match gives an empty set. A failed lookup should stop the check. The old Bash loop treated patterns as regular expressions and searched for a login as a substring, so it could confuse ann with joann.

This is a text check. Moving a comment can count as adding one, and a string literal can match. For precise results use a parser to identify directives in comments and compare their locations with added lines. Run ESLint and the TypeScript compiler too, so deleting the comment exposes the original problem.

## Was the backlog actually shrinking?

In February 2022 I tried counting lines containing `eslint-disable` in Git history. Three snapshots survived in the script.

| Date | Matching lines |
| --- | ---: |
| 2021-12-28 | 4,660 |
| 2022-01-12 | 4,613 |
| 2022-01-25 | 4,628 |

The count fell by 47 and then climbed by 15. These snapshots predate the September check, so they cannot tell us whether the ownership rule worked. They do show why I wanted to watch new suppressions as well as the total.

The original loop checked out every commit, then searched all tracked files. A failed checkout could leave the loop counting the previous revision again. Git can search the committed tree directly. Run this PowerShell 7 version from the repository root on the branch you want to measure.

```powershell
$commits = git log --first-parent --reverse --format='%H,%cI' HEAD
if ($LASTEXITCODE) { throw 'Cannot read history' }

foreach ($entry in $commits) {
    $sha, $date = $entry -split ',', 2
    $lines = git grep -I -F -e 'eslint-disable' $sha -- '*.ts' '*.tsx'
    if ($LASTEXITCODE -notin 0, 1) { throw "Cannot inspect $sha" }
    [pscustomobject]@{
        Date = $date
        Commit = $sha
        Lines = @($lines | Where-Object { $_ }).Count
    }
}
```

This version follows the first parent through merges, uses committer dates and restricts the count to TypeScript and TSX files. To compare with the original measurement, keep the same file scope across all revisions. A matching line can contain several rule names or just an example string. Count each matching line once regardless of how many violations it hides.

I checked three commits with zero, two and one matching lines. The zero matters because git grep exits with status 1 when it finds nothing. An uncommitted edit stayed in place and did not affect the result.
