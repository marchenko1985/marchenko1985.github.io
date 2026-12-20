# Make a bullet list with links in Slack Block Kit

Put a `rich_text_list` with `style` set to `bullet` inside the `rich_text` block. Each `rich_text_section` becomes one bullet. The separate text element containing a space keeps the bold label and the link apart.

```json
{
	"blocks": [
		{
			"type": "rich_text",
			"elements": [
				{
					"type": "rich_text_list",
					"elements": [
						{
							"type": "rich_text_section",
							"elements": [
								{
									"type": "text",
									"text": "hello",
									"style": {
										"bold": true
									}
								},
								{
									"type": "text",
									"text": " "
								},
								{
									"type": "link",
									"url": "https://microsoft.com",
									"text": "link"
								},
								{
									"type": "text",
									"text": " "
								}
							]
						},
						{
							"type": "rich_text_section",
							"elements": [
								{
									"type": "text",
									"text": "test"
								}
							]
						}
					],
					"style": "bullet",
					"indent": 0
				}
			]
		}
	]
}
```

![Rendered Slack bullets with an inline link](screenshot.png)
