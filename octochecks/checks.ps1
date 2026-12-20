if ($OctopusParameters) { # we are inside octopus
  $headers = @{"X-Octopus-ApiKey" = $OCTOPUS_APIKEY}
  $projectId = $OctopusParameters["Octopus.Project.Id"]
} else { # local run
  $headers = @{"X-Octopus-ApiKey" = $env:OCTOPUS_APIKEY}
  $projectId = "Projects-1"
}

$project = Invoke-RestMethod "https://example.octopus.app/api/projects/$projectId" -Headers $headers
$failed = 0

# VARIABLES

$variables = Invoke-RestMethod "https://example.octopus.app$($project.Links.Variables)" -Headers $headers | Select-Object -ExpandProperty Variables
$owner = $variables | Where-Object Name -EQ 'Owner'
if (-not $owner) {
  Write-Host "- 'Owner' variable is missing"
  $failed += 1
} else {
  # TODO: check if owner is a valid email
  # TODO: cehck if owner is not deactivated
}

$repository = $variables | Where-Object Name -EQ 'Repository'
if (-not $repository) {
  Write-Host "- 'Repository' variable is missing"
  $failed += 1
}

# CHANNELS

$channels = Invoke-RestMethod "https://example.octopus.app/api/projects/$projectId/channels" -Headers $headers | Select-Object -ExpandProperty Items
$process = Invoke-RestMethod "https://example.octopus.app$($project.Links.DeploymentProcess)" -Headers $headers

foreach($step in $process.Steps) {
  foreach($action in $step.Actions) {
    if ($action.IsDisabled) { continue }
    foreach($package in $action.Packages) {
      $name = $package.Name
      if (-not $name) {
        $name = $package.PackageId
      }
      foreach($channel in $channels) {
        $found = $false
        foreach($rule in $channel.Rules) {
          if ($rule.ActionPackages | Where-Object DeploymentAction -EQ $action.Name | Where-Object { -not $_.PackageReference -or $_.PackageReference -EQ $package.Name }) {
            $found = $true
            break
          }
        }
        if (-not $found) {
          Write-Host "- '$name' has no rules for '$($channel.Name)' channel"
          $failed += 1
        }
      }
    }
  }
}


# KUBERNETES RESOURCES

foreach($step in $process.Steps) {
  foreach($action in $step.Actions) {
    if ($action.IsDisabled) { continue }
    if ($action.ActionType -ne 'Octopus.KubernetesDeployContainers') { continue }
    $containers = $action.Properties.'Octopus.Action.KubernetesContainers.Containers' | ConvertFrom-Json
    foreach($container in $containers) {
      if (-not $container.Resources.limits.cpu) {
        Write-Host "- '$($container.Name)' container has no cpu limits defined"
        $failed += 1
      }
      if (-not $container.Resources.limits.memory) {
        Write-Host "- '$($container.Name)' container has no memory limits defined"
        $failed += 1
      }
      if (-not $container.Resources.requests.cpu) {
        Write-Host "- '$($container.Name)' container has no cpu requests defined"
        $failed += 1
      }
      if (-not $container.Resources.requests.memory) {
        Write-Host "- '$($container.Name)' container has no memory requests defined"
        $failed += 1
      }
    }
  }
}

if ($failed) {
  Write-Host ""
  Write-Host "$failed checks failed"
  exit 1
} else {
  Write-Host "All checks passed"
}
