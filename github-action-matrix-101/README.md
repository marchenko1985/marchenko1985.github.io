# Pass a dynamic matrix between GitHub Actions jobs

The setup job writes one line of JSON to `GITHUB_OUTPUT`. A job output exposes that step output to the next job. `fromJSON` converts it back into an object before GitHub expands the matrix.

```yaml
name: build-matrix
on: workflow_dispatch
jobs:
  plan:
    runs-on: ubuntu-latest
    outputs:
      matrix: ${{ steps.collect.outputs.matrix }}
      count: ${{ steps.collect.outputs.count }}
    steps:
      - id: collect
        shell: pwsh
        run: |
          $items = @('A', 'B', 'C')
          $json = ConvertTo-Json -Compress -InputObject @{ letter = $items }
          "matrix=$json" >> $env:GITHUB_OUTPUT
          "count=$($items.Count)" >> $env:GITHUB_OUTPUT
  build:
    needs: plan
    if: needs.plan.outputs.count != '0'
    runs-on: ubuntu-latest
    strategy:
      matrix: ${{ fromJSON(needs.plan.outputs.matrix) }}
    steps:
      - env:
          LETTER: ${{ matrix.letter }}
        run: printf '%s\n' "$LETTER"
```

I kept mixing up the IDs. `collect` names the step, `plan` names the job, `matrix` names the output and `letter` names the axis. Comparing the serialized output to `{"letter":[]}` depends on whitespace. Check a separate count before expanding an empty matrix.

- `{"letter":["A","B","C"]}` creates three jobs.
- `{"user":[{"name":"Alex","team":"docs"}]}` creates one job and exposes `matrix.user.name` and `matrix.user.team` together.
- `{"env":["dev","test","prod"],"domain":["a.example","b.example"]}` creates six jobs. Use an `include` list for specific pairs.

The producer can also be Bash writing compact JSON or github-script using `core.setOutput`. Pass matrix values through environment variables to avoid interpolating untrusted data as shell code.
