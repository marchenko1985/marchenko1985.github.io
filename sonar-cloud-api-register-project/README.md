# Register a GitHub repository in SonarCloud before its first analysis

I wanted a .NET 6 GitHub Actions workflow to derive the project key and register the project once. My example used GitHub organization `contoso`, repository `demo`, Sonar organization `acme` and project key `contoso_demo`. The organization names are independent.

| Step in the original [Web API](https://sonarcloud.io/web_api) | Parameters or check |
| --- | --- |
| `GET /api/projects/search` | Set `organization=acme` and `q=demo`. Compare the exact key in the result. |
| `POST /api/projects/create` | For an absent key use `organization=acme`, `name=demo` and `project=contoso_demo`. |
| `GET /api/project_branches/list` | Supply `project=contoso_demo` and inspect which branch is marked main. |
| `POST /api/project_branches/rename` | With a verified naming mismatch and no conflict, supply `project=contoso_demo` and `name=main`. |

An empty search and a failed request are different outcomes. I saw `The 'organization' parameter is missing` when the organization was omitted. If two builds race to create the project, read the exact key again before deciding what failed.

My GitHub default was `main` while Sonar expected `master`. I originally deleted a conflicting branch before renaming. That can lose analysis history. Check the current main-branch controls and preserve existing analysis first. `git symbolic-ref --short refs/remotes/origin/HEAD` shows the local remote default when available. A shallow Actions checkout can lack that reference.

The [TypeScript prototype](sonar.ts) records the original API flow. Review its branch operations before use and supply credentials privately.
