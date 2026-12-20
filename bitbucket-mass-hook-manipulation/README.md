# Audit a Slack webhook across Bitbucket Cloud repositories

I needed to add the same push notification to many repositories and update the ones that already had it. The easy mistake was to follow `next` for repositories and inspect only the first page of hooks. A second run could then create duplicates.

With authenticated `$headers`, a workspace slug and the expected receiver URL in `$desiredUrl`, preview the changes without printing webhook URLs.

```powershell
function Get-BitbucketItems($uri) {
    while ($uri) {
        $page = Invoke-RestMethod -Headers $headers -Uri $uri
        $page.values
        $uri = $page.next
    }
}

foreach ($repo in Get-BitbucketItems "https://api.bitbucket.org/2.0/repositories/$workspace") {
    $hooks = @(Get-BitbucketItems $repo.links.hooks.href |
        Where-Object description -eq 'Slack')
    $action = if (!$hooks.Count) { 'Create' }
    elseif ($hooks.Count -gt 1) { 'Review duplicates' }
    elseif (!$hooks[0].active -or $hooks[0].url -cne $desiredUrl -or
            $hooks[0].events -notcontains 'repo:push') { 'Update' }
    else { 'Keep' }
    [pscustomobject]@{ Repository = $repo.full_name; Action = $action }
}
```

For a missing hook, POST to the hooks collection. For a unique match, PUT to its self link. Include `description`, `url`, `active` and the desired `events` array, preserving any other subscriptions you still need. Check the receiver accepts Bitbucket payloads. Slack incoming webhooks expect Slack messages and may need a relay.
