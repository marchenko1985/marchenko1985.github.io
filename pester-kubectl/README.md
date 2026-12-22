# Test a PowerShell function that calls kubectl without a cluster

I wanted to test two things. Did the function ask kubectl for the right resource and output format? Did it count the objects in the response?

The July 2021 test used a Pester parameter filter and a small JSON response. There is one extra detail for a machine without Kubernetes tooling. Pester needs a command to mock. Define a local function called kubectl that throws if any arguments fall outside the mock. This also keeps an unexpected call away from a real cluster.

Save this reconstruction as NodeCount.Tests.ps1.

```powershell
BeforeAll {
    function kubectl { throw "Unexpected kubectl call: $args" }

    function Get-NumberOfNodes {
        $nodes = kubectl get no -o json | ConvertFrom-Json
        return $nodes.items.Count
    }
}

Describe 'Get-NumberOfNodes' {
    It 'counts the items returned by the expected command' {
        Mock kubectl -ParameterFilter {
            ($args -join ' ') -eq 'get no -o json'
        } -MockWith { '{"items":[{},{}]}' }

        Get-NumberOfNodes | Should -Be 2
        Should -Invoke kubectl -Times 1 -Exactly
    }
}
```

I ran this with PowerShell 7 and Pester 5.7.1.

```powershell
Import-Module Pester -RequiredVersion 5.7.1
Invoke-Pester -Path ./NodeCount.Tests.ps1 -Output Detailed
```

The test passed with two items. To check the test itself, I changed only the function call to `kubectl get pods -o json`. The mock no longer matched and the local stub threw `Unexpected kubectl call: get pods -o json`. An unconditional mock would have happily returned two nodes for a request for pods.

The stub has no declared parameters, so the native-style arguments arrive in `$args`. Joining them works for these four simple tokens. For arguments containing spaces, compare the number and values of the individual arguments instead.

In the original project the function lived in foo.ps1. To use a separate production file, replace the Get-NumberOfNodes definition inside BeforeAll with `. "$PSScriptRoot/foo.ps1"`. Keep the throwing stub in the test. This checks command construction and JSON handling. A separate integration test would be needed for cluster permissions and actual kubectl exit codes.
