# How long did a pull request wait for its first review?

I wanted to split time to merge into smaller intervals. A pull request opened on Monday and reviewed on Thursday might have spent three days in draft, or three days waiting for someone to look at it.

I found a mistake in my first report. Both the first request and the first review came from the same `review_requested` event. That measured when someone asked for feedback. To find when feedback actually arrived I needed `reviewed` and a different timestamp field.

For a merged pull request, fetch its metadata and the **issue timeline** with the same number. Here's a read-only PowerShell example using an authenticated GitHub CLI.

```powershell
$repo = 'owner/repo'
$number = 123
$pull = gh api "repos/$repo/pulls/$number" | ConvertFrom-Json
if ($LASTEXITCODE -or !$pull.merged_at) { throw 'Expected a merged pull request' }
$pages = gh api --paginate --slurp "repos/$repo/issues/$number/timeline?per_page=100" |
    ConvertFrom-Json -NoEnumerate
if ($LASTEXITCODE) { throw 'Could not load timeline' }
$events = foreach ($page in $pages) { $page }
```

This reconstruction measures elapsed hours. It counts submitted reviews, including comments submitted as a review. Ordinary conversation comments don't count.

```powershell
function Get-ReviewTiming($pull, $events) {
    $opened = [datetimeoffset]$pull.created_at
    $merged = [datetimeoffset]$pull.merged_at
    $requests = @($events | Where-Object event -eq 'review_requested' |
        ForEach-Object { [datetimeoffset]$_.created_at } | Sort-Object)
    $reviews = @($events | Where-Object { $_.event -eq 'reviewed' -and $_.submitted_at } |
        ForEach-Object { [datetimeoffset]$_.submitted_at } |
        Where-Object { $_ -le $merged } | Sort-Object)

    [pscustomobject]@{
        Number = $pull.number
        TotalHours = ($merged - $opened).TotalHours
        ToRequestHours = if ($requests.Count) {
            ($requests[0] - $opened).TotalHours
        }
        WaitHours = if ($requests.Count -and $reviews.Count -and
                        $reviews[0] -ge $requests[0]) {
            ($reviews[0] - $requests[0]).TotalHours
        }
        AfterLastReviewHours = if ($reviews.Count) {
            ($merged - $reviews[-1]).TotalHours
        }
        Reviews = $reviews.Count
    }
}
Get-ReviewTiming $pull $events
```

For a PR opened at 09:00 UTC, requested at 11:00, reviewed at 14:00 and 16:00 and merged at 17:00, the result is eight hours total, two before the request, three waiting and one after the last review. The remaining two hours are between reviews.

Leave missing intervals blank. My old fallbacks used creation time for a missing request and merge time for a missing review. That made an unreviewed merge look like an immediate response. A review before the first request is also possible. This calculation leaves the wait blank in that case.

This is a PR-level measure. The first submission might come from a bot or someone other than the requested reviewer. For individual response times, match identities and handle removed and repeated requests. For time spent in draft, inspect `ready_for_review` and `convert_to_draft` separately.

The original report also extracted a Jira key from the PR body and subtracted issue creation from its last update. A comment after delivery changes that number. I'd use the transition into the relevant completed status if I needed a delivery date.
