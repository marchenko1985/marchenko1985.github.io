# Triggering a GitHub Actions workflow in another repository

To start `stage.yml` in repository B from a job in repository A, send a `workflow_dispatch` event to B. The destination workflow must exist on B's default branch and accept manual dispatch.

```yaml
# Repository B, .github/workflows/stage.yml
on:
  workflow_dispatch:
```

Add the following step to the calling job in A. The original example used `actions/github-script@v5`. This revision uses v8 and keeps the same REST call.

```yaml
- uses: actions/github-script@v8
  with:
    github-token: ${{ secrets.ACTIONS_TOKEN }}
    script: |
      await github.rest.actions.createWorkflowDispatch({
        owner: 'example-org',
        repo: 'repository-b',
        workflow_id: 'stage.yml',
        ref: 'master',
      });
```

Replace the owner, repository and ref with B's values. The ref selects the branch or tag to run in B, regardless of the branch that triggered A.

The original note called `workflow_dispatch` a permission. It is the event name. A's built-in `GITHUB_TOKEN` is scoped to A. One option is to store a fine-grained token as `ACTIONS_TOKEN` in A, granting **Actions: write** on B. See [GitHub's workflow dispatch endpoint](https://docs.github.com/en/rest/actions/workflows#create-a-workflow-dispatch-event).

The step waits for GitHub to accept the request. A successful step does not tell you whether the job in B passed.
