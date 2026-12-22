# Which deployment serves this GraphQL subgraph?

Suppose the gateway sends books queries to books.example.org. Two deployment projects both claim to publish books. One serves the old endpoint and still has a perfectly plausible owner. Which team do I call?

In May 2022 I used PowerShell to generate a service catalog from Apollo and Octopus Deploy. The useful clue was the URL the graph actually routed to. I could compare its hostname with both the Kubernetes Service and the external hostname configured by the deployment.

## Reconstruct the two inventories

The archived Apollo query selected a graph and variant, then read the names and routing URLs from implementingServices. The script used the variant called current. The registry API may have changed since then. The two fields to recover for each subgraph are name and url.

For Octopus, I walked enabled projects and followed their variable sets and deployment processes. These were the conventions in that installation.

| Information | Where it came from |
| --- | --- |
| Published subgraph name | ServiceName or ApolloGraphServiceName project variable |
| External hostname | Binding variable |
| Internal hostname | Kubernetes action's ServiceName plus the target namespace and DNS suffix |
| Code and contact | Repository and Owner variables |
| Deployment and scaling | DeploymentName, Replicas and the autoscaler manifest in CustomResourceYaml |

Resolve scoped variables for the environment that serves the selected variant. A variable might hold a literal, a reference such as `#{Replicas}` or several values with different scopes. Keep unresolved values visible. If a project deploys several services, pair each route with its own deployment action.

## Match the name first, then the host

The old script used PowerShell's -match against the complete URL and skipped entries it couldn't match. That makes books match old-books, treats dots as regular expression wildcards and can even match text in a path. An empty pattern matches everything.

Here is a PowerShell 7 reconstruction with synthetic inputs. Hosts contains the exact DNS names accepted for that deployment. Iterate over the registry entries first so a live route stays in the report even when its deployment is missing.

```powershell
function Find-SubgraphProject($graph, $projects) {
    $uri = $null
    $valid = [uri]::TryCreate($graph.Url, [UriKind]::Absolute, [ref]$uri) -and
             $uri.Scheme -in 'http', 'https' -and $uri.Host

    $sameName = @($projects | Where-Object { $_.Name -ceq $graph.Name })
    $hits = @($sameName | Where-Object { $valid -and $_.Hosts -contains $uri.Host })

    $state = if (!$valid) { 'Invalid URL' }
        elseif (!$sameName.Count) { 'Unknown name' }
        elseif (!$hits.Count) { 'Host mismatch' }
        elseif ($hits.Count -gt 1) { 'Ambiguous' }
        elseif ([string]::IsNullOrWhiteSpace($hits[0].Owner)) { 'Missing owner' }
        else { 'Matched' }

    [pscustomobject]@{
        Subgraph = $graph.Name
        Host = $uri.Host
        Status = $state
        Candidates = ($sameName.Id -join ', ')
        Project = if ($hits.Count -eq 1) { $hits[0].Id }
        Owner = if ($hits.Count -eq 1) { $hits[0].Owner }
    }
}

$projects = @(
    @{ Id='P1'; Name='books'; Hosts=@('books.demo.svc', 'books.example.org'); Owner='Library' }
    @{ Id='P2'; Name='books'; Hosts=@('old-books.example.org'); Owner='Archive' }
)
$graph = @{ Name='books'; Url='https://books.example.org/graphql' }
Find-SubgraphProject $graph $projects
```

The result is P1, owned by Library. Changing the URL to https://old-books.example.org/graphql selects P2. Here are the other cases I checked.

| Change | Result |
| --- | --- |
| Use books.example.org.other.test as the host | Host mismatch |
| Supply a relative URL | Invalid URL |
| Use an unregistered project name | Unknown name |
| Clear the only matching project's owner | Missing owner |
| Give both projects the same internal host and route to it | Ambiguous |

If several subgraphs share one ingress hostname, add the port and route path to the comparison or store an explicit project ID. Where two candidates remain, show both IDs and leave the owner blank. Picking the first project makes the report depend on API ordering.

## Make the result useful during an incident

The original output was a table with service, CI/CD, deployment and owner columns. From one row I could open the repository README, inspect the Octopus release, find the Kubernetes deployment and contact its owner. A companion script grouped projects by Slack contact and listed projects without one.

I would also record the variant, environment and collection time, then list enabled deployment actions with no corresponding route in a separate section. An unmatched action could be a migration in progress. Check it before declaring the service unused.

This catalog describes configured routing. A deployment can fail after the configuration was saved. Confirm the live Service endpoints and rollout status before treating the catalog as evidence of what handled a request. For the reverse lookup starting with a workload, see [finding a build owner](../../../2024/07/repository-build-owners/README.md).
