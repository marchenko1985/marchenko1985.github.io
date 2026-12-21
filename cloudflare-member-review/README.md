# Reviewing Cloudflare members against an Entra directory

The awkward part of offboarding was that some people still had their old company email domain in one system. A direct set difference would put active colleagues on the removal list.

The original PowerShell job took enabled Entra users, mapped a known domain rename, excluded exceptions and ignored external collaborators. It stopped if more than three accounts were about to be removed. That's a useful signal that an upstream lookup might have failed.

I'd keep the comparison independent of the API calls. This version accepts email addresses and only prints candidates.

```powershell
function Get-MemberReview($enabled, $members, $exceptions) {
    $active = @{}
    foreach ($address in $enabled) {
        if ([string]::IsNullOrWhiteSpace($address)) { continue }
        $key = $address.Trim() -replace '@old\.example$', '@new.example'
        $active[$key] = $true
    }
    if (!$active.Count) { throw 'No enabled addresses returned' }

    $review = foreach ($address in $members) {
        if ([string]::IsNullOrWhiteSpace($address)) { continue }
        $key = $address.Trim() -replace '@old\.example$', '@new.example'
        if ($key -notmatch '@new\.example$') { continue }
        if ($key -in $exceptions -or $active.ContainsKey($key)) { continue }
        $address
    }
    if (@($review).Count -gt 3) { throw 'Unexpected number of candidates' }
    $review
}

Get-MemberReview -enabled @('alex@old.example') -members @(
    'Alex@new.example', 'guest@outside.example',
    'service@new.example', 'former@new.example'
) -exceptions @('service@new.example')
```

Only `former@new.example` should appear. Supply exceptions in the current domain. Only map domains if the organization really preserved the local part of every address.

For the live inputs, the directory query was `az ad user list --filter "accountEnabled eq true" --query "[].mail" -o json`. Check its exit status and resolve missing mail values separately. On Cloudflare, request `GET /accounts/{account_id}/members` and collect the user email from each membership. The old script asked for page 1 with 50 results. Follow the pagination metadata through the last page and stop on any failed response.

A short list can still be wrong. Check aliases, invitations, account ownership and emergency access before deciding what to revoke. Keep the original membership ID alongside the email for that review.
