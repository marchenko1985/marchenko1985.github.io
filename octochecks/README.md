# Check Octopus deployment policies with a required first step

Teams could edit their own Octopus processes. We wanted a visible failure before deployment if a project lacked an owner, repository, package rules or Kubernetes resources. The [PowerShell checks](checks.ps1) inspect enabled actions and require CPU and memory requests and limits for container deployments.

I tested the step template on one project and inspected the resulting process JSON. The installer was meant to put that template first and mark it required. Before a bulk rollout, compare the new process with the original, preserve existing parameters and use a scoped sensitive variable for Octopus access.

The weak point was enforcement. An editor who could change the process could also disable its checks. A scheduled reconciliation or [deployment subscription](../nginx-powershell/README.md) could detect drift after the fact. It could not stop the deployment that triggered the event. Use a separate permission boundary for mandatory controls. For this experiment the useful outcome was early feedback and a report of exceptions.
