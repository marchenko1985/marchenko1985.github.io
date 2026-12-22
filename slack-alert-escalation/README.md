# Escalate a Slack alert when nobody reacts within 30 minutes

An alert could sit in a busy channel with no indication that anyone had seen it. Our scheduled PowerShell job used an emoji reaction as a cheap acknowledgement. It read conversations.history, selected messages from the alerting app, added its own `arrow_up` reaction and mentioned the responder in a thread under the original alert.

## Which alerts qualify?

This reconstruction uses exact elapsed seconds. The original rounded to minutes, so a message could qualify slightly early. The ten-hour upper bound kept a restart from escalating the entire channel history.

```powershell
function Select-UnacknowledgedAlert($messages, $appId, $now) {
    foreach ($message in $messages) {
        if ($message.app_id -cne $appId -or $message.reactions) { continue }
        $age = $now - [decimal]$message.ts
        if ($age -ge 1800 -and $age -lt 36000) { $message }
    }
}

$now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
Select-UnacknowledgedAlert $messages $appId $now
```

Supply the messages from all [history pages](https://docs.slack.dev/reference/methods/conversations.history/) in the time window. Keep the original ts string for thread_ts when calling [chat.postMessage](https://docs.slack.dev/reference/methods/chat.postMessage/). A timestamp converted to a number for arithmetic can lose the exact representation Slack expects.

## What happens on the next run?

The same test that skipped acknowledged alerts also skipped messages the job had marked itself. That saved a database, but it made the order of operations matter. If reactions.add succeeds and posting the thread reply fails, the next run sees a reaction and silently skips the alert.

For a small job I would post the reply first, check Slack's JSON ok field and only then add the marker. A failed marker can now produce a duplicate reminder. If that matters, persist the channel and original message timestamp together with the escalation result and reconcile uncertain deliveries against the thread before retrying. Avoid overlapping runs.

Any emoji counted in the original. If the channel also uses reactions for discussion, agree on a specific acknowledgement emoji and check who added it. Acknowledgement still says nothing about whether the incident is resolved.
