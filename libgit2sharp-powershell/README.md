# Which commits and files are unique to a branch? Ask Git from PowerShell and C#

I wanted to list the commits on `dev` that hadn't reached `master` and inspect the files each one changed. A diff between the two branch tips can be misleading here. If someone added a file on master yesterday, comparing master to dev shows a deletion even though nobody on dev touched that file.

Here's a small repository that makes the distinction visible. Each commit after A adds one file.

```text
    B (a.txt) -- C (b.txt)   dev
   /
  A
   \
    D (c.txt)                master
```

Run `git rev-list --left-right --count dev...master` and you get 2 and 1. Swap the arguments and you swap the counts. For the actual review, start with `git log master..dev` and compare each commit with its parent.

## Keep the Git objects available to the script

My C# experiment put the commits reachable from master into a HashSet and filtered dev against it. The PowerShell version compared SHA strings. Here I use LibGit2Sharp's CommitFilter to express that same set difference directly.

The part that took some fiddling in 2017 was calling the generic `Diff.Compare<Patch>` overload from PowerShell. I put that call in a tiny C# method and compiled it with Add-Type. PowerShell 7.3 added explicit generic method invocation, but the wrapper remains useful for sharing the same operations with a C# program.

This reconstruction uses PowerShell 7.6.9 on Linux x64. Extract the NuGet packages [LibGit2Sharp 0.31.0](https://www.nuget.org/packages/LibGit2Sharp/0.31.0) and [LibGit2Sharp.NativeBinaries 2.0.323](https://www.nuget.org/packages/LibGit2Sharp.NativeBinaries/2.0.323) into the working directory. Copy the shared library from `runtimes/linux-x64/native` beside `lib/net8.0/LibGit2Sharp.dll`. Point `./sample` at a clone with both local branches. The compiler option suppresses CS1701 for the .NET 8 assembly reference under the .NET 10 host.

```powershell
$ErrorActionPreference = 'Stop'
$dll = (Resolve-Path ./lib/net8.0/LibGit2Sharp.dll).Path
Add-Type -Path $dll
Add-Type -CompilerOptions '/nowarn:1701' -ReferencedAssemblies $dll -TypeDefinition @'
using LibGit2Sharp;

public static class Review {
    public static Patch Changes(Repository repo, Commit parent, Commit commit) {
        return repo.Diff.Compare<Patch>(parent.Tree, commit.Tree);
    }

    public static HistoryDivergence Distance(Repository repo, Branch dev, Branch main) {
        return repo.ObjectDatabase.CalculateHistoryDivergence(dev.Tip, main.Tip);
    }
}
'@

$repo = [LibGit2Sharp.Repository]::new((Resolve-Path ./sample).Path)
try {
    $dev = $repo.Branches['dev']
    $main = $repo.Branches['master']
    $delta = [Review]::Distance($repo, $dev, $main)
    "dev is $($delta.AheadBy) ahead and $($delta.BehindBy) behind master"

    $filter = [LibGit2Sharp.CommitFilter]::new()
    $filter.IncludeReachableFrom = $dev.Tip
    $filter.ExcludeReachableFrom = $main.Tip
    foreach ($commit in $repo.Commits.QueryBy($filter)) {
        $parents = @($commit.Parents)
        if ($parents.Count -ne 1) { continue }
        $patch = [Review]::Changes($repo, $parents[0], $commit)
        try {
            foreach ($file in $patch) {
                "$($commit.MessageShort) $($file.Status) $($file.Path)"
            }
        } finally { $patch.Dispose() }
    }
} finally { $repo.Dispose() }
```

With B and C committed as “first” and “second”, I got this output while master was checked out.

```text
dev is 2 ahead and 1 behind master
second Added b.txt
first Added a.txt
```

## Where the counts stop matching the report

The original patch example called `Parents.Single()`. That throws on both a root commit and a merge. The script skips those in the file report but still includes them in the history counts. To see what a merge brought into the receiving branch, compare the merge tree with its first parent. To inspect a root commit, compare against an empty tree.

A cherry-pick is another useful test. Cherry-pick B onto master and run the script again. B is still reachable only from dev even though both branches now contain a.txt. The question has changed from commit identity to equivalent changes. Try `git cherry master dev` to check patch equivalence. Fetch first if you intend to compare against a current remote branch and use the corresponding remote-tracking ref.
