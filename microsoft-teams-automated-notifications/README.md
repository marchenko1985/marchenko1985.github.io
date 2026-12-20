# Send an Alertmanager notification to Microsoft Teams

I compared Teams with Slack for automated channel messages. For an existing system that could already send mail, the easiest route was the channel’s email address when enabled by the tenant. Structured alerts needed a webhook and a card.

The 2024 experiment used an Incoming Webhook connector. For a new setup select a supported Teams Workflow webhook trigger, check its authentication requirements and assign a co-owner. Keep the callback URL private. The connector and Workflow payload contracts can differ.

## Minimal Adaptive Card

```json
{
  "type": "message",
  "attachments": [{
    "contentType": "application/vnd.microsoft.card.adaptive",
    "content": {
      "type": "AdaptiveCard",
      "version": "1.2",
      "body": [
        { "type": "TextBlock", "weight": "Bolder", "text": "API latency is high" },
        { "type": "TextBlock", "wrap": true, "text": "Check the latest rollout." }
      ]
    }
  }]
}
```

I also tried the older MessageCard format. It has a different schema. Start with the smallest card the receiver accepts and check desktop and mobile rendering in the target host. A mention needs a matching `<at>Name</at>` in the text and a mention entity under `msteams.entities` with a supported identity. Plain email text alone did not implement a mention.

## Mapping an Alertmanager group

The adapter looked for `annotation_owner` in group labels, common labels and the individual alerts, then tried `owner` and `tag_owner`. Map these through a trusted directory. If owners differ, split the group or omit the mention. Using the first alert’s owner for every alert can page the wrong person.

For each alert show firing or resolved status, severity and an approved subset of labels. Link to the runbook or dashboard with `Action.OpenUrl`. My first payload mixed a version 1.0 card with a Table element introduced in 1.5. Use a supported schema version or a FactSet. Verify receiver delivery and rendering separately.

[Adaptive Card designer](https://adaptivecards.io/designer/) · [Samples](https://adaptivecards.io/samples/)
