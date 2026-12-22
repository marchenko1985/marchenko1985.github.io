# Check the main branch before registering a repository in SonarCloud

I had GitHub Actions for both `dotnet` and classic MSBuild projects. The part worth keeping was a smaller action that ran before analysis. It tried to make the SonarCloud project agree with GitHub about the repository's default branch.

Imagine the repository uses `main`. Sonar has a main branch called `master` and an ordinary branch called `main` with analysis history. Renaming `master` to `main` now collides. More importantly, **which history should survive?**

## What the action did in 2023

It read `repository.owner.login`, `repository.name` and `repository.default_branch` from the GitHub event. A pull request's head branch would be the wrong input here. The Sonar organization was a separate input. We used `owner_repo` as the project key by convention.

1. Search `/api/projects/search` with the Sonar organization and repository name. The action checked both the key and display name before deciding to create a project via `/api/projects/create`.
2. List branches with `/api/project_branches/list?project=owner_repo`. Look at `isMain`, not the first result.
3. If the desired name belonged to a secondary branch, the original code deleted that branch and then called `/api/project_branches/rename` on the main branch.

That last step could discard the very analysis I wanted to keep. It could also leave the project half changed if the rename failed. I would keep the discovery step and replace the automatic writes with a decision like this.

```js
function plan(branches, desired) {
  if (!desired) throw Error("Missing repository default branch");
  const mains = branches.filter(b => b.isMain);
  if (mains.length !== 1) return "inspect project";
  if (mains[0].name === desired) return "already aligned";
  if (branches.some(b => b.name === desired)) return "review both histories";
  return "review rename";
}
```

For `[{name: "master", isMain: true}, {name: "main", isMain: false}]` and target `main`, I would compare the last analyzed commits with GitHub and check the current product's branch management options. Changing which branch is primary and renaming a branch have different effects. A fresh empty project and an established project deserve different treatment.

A name search can miss a renamed project or a later page. Prefer the stored project key or repository binding for existing projects. Check visibility and permissions before interpreting an empty response as permission to create anything. If two workflows can register the same repository, serialize the operation and read the resulting state again.

## Where this fitted in the build

The SDK workflow collected OpenCover output via `dotnet test --collect:"XPlat Code Coverage" -- DataCollectionRunSettings.DataCollectors.DataCollector.Configuration.Format=opencover` with a collector installed in the test project. The intended scanner report glob was `**/TestResults/**/coverage.opencover.xml`. The older Windows workflow restored the solution with NuGet and built it with MSBuild.

The archived scanner begin and end steps were commented out. I would verify registration separately from analysis, then check that scanner begin runs before the build, tests produce the expected file and scanner end imports it in the same workspace. The API paths above describe the archived client. Check the current service API and permissions before reusing them.
