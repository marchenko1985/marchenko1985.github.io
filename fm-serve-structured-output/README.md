# What can I automate locally with Apple's fm command?

For a new automation I start with a handful of real inputs and a shell command. If I can describe the job as choosing a label, extracting fields or rewriting a short passage, Apple's on-device model is worth trying. For exact counts, calculations or a sequence of decisions, I keep those parts in code or give the plan to a stronger model.

I tested `/usr/bin/fm` on an M5 Mac with 32 GB of memory and macOS 27.0 in September 2026. It exposed AFM 3 Core Advanced through the Foundation Models framework. These results describe that build and small synthetic test sets. For a native app, see [calling Foundation Models from Swift](../../04/apple-intelligence-on-device-llm/README.md).

## Try one input

```bash
fm available
printf '%s\n' 'The export finished but the CSV has no rows.' |
  fm respond --no-stream -g -i 'Choose one label. Reply only with bug, feature or question.'
```

`-g` selects greedy decoding. With `--no-stream` the script can wait for a complete response and check the exit status before using it. Reject a label outside the allowed set.

```bash
fm count-tokens < incident.md
fm respond --no-stream --tool ocr --image screenshot.png --text "Transcribe the file path line exactly."
fm respond --no-stream -i 'Summarize in three bullets. Keep dates, numbers and the root cause.' < incident.md
```

Input and output shared an 8,192-token context. I split documents above roughly 6,000 input tokens to leave space for instructions and a response. Short prompts started producing text in about 0.2–0.5 seconds and streamed at roughly 42 tokens per second. Parallel requests queued in the browser experiment.

### Getting a constrained label on the command line

For a script I would replace the free-text label above with this reduced CLI schema. Save it as `ticket.json`. The order list names the properties to generate.

```json
{
  "title": "Ticket",
  "type": "object",
  "properties": {"label": {"type": "string", "enum": ["bug", "feature", "question"]}},
  "required": ["label"],
  "x-order": ["label"],
  "additionalProperties": false
}
```

```bash
set -o pipefail
printf '%s\n' 'The export finished but the CSV has no rows.' |
  fm respond --no-stream -g --schema ticket.json -i 'Classify this support ticket.' |
  jq -er '.label | select(. == "bug" or . == "feature" or . == "question")'
```

A response such as `{"label":"bug"}` produces `bug`. Check the pipeline exit status before routing a ticket. A missing label leaves `jq -e` without a result and makes the pipeline fail.

## Which tasks worked?

| Trial | What I would trust it to do |
| --- | --- |
| Classification | It labelled 8/8 commit types and roughly 7/8 ticket categories correctly. Let it suggest a queue. It tended to overstate priority. |
| Summaries | It kept the important numbers in a 1,100-token incident report. For logs, count and group failures first, then ask for an explanation. |
| Editing | Formal and casual rewrites preserved 61/61 facts. Asking for shorter text kept only 54/61. Check names, dates and amounts after shortening. |
| Languages | It understood Ukrainian and Russian in these tests. Proofreading fixed 21/26 planted English errors but only 5/10 across Ukrainian and Russian. |
| Titles and filenames | 16/18 titles were useful. Only 1/18 filenames met the initial kebab-case request. Ask for a title and generate the slug in code. |
| Images | It could read an error screenshot but also invented a plausible URL for a QR code. Use a barcode decoder for exact payloads. |
| Code | Simple one-liners worked. A duration parser failed even with the regex supplied. Run tests before using generated logic. |

A larger experiment used the same model to [handle browser actions for Claude](../apple-model-browser-controls/README.md). Picking a control from a short list worked much better than deciding where to navigate next.

## Call it from another program

Run `fm serve` in one terminal. It listens on loopback at port 1976 by default. In another terminal, check availability and send an OpenAI-style Chat Completions request.

```bash
curl -fsS http://127.0.0.1:1976/health
curl -fsS http://127.0.0.1:1976/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "system",
    "messages": [{"role":"user","content":"Classify this ticket. The CSV export is empty."}],
    "max_completion_tokens": 100,
    "response_format": {
      "type": "json_schema",
      "json_schema": {
        "name": "Ticket",
        "schema": {
          "type": "object",
          "properties": {"label":{"type":"string","enum":["bug","feature","question"]}},
          "required": ["label"],
          "additionalProperties": false
        }
      }
    }
  }' | jq -er '.choices[0].message.content | fromjson | .label'
```

The server rejected `json_object` with HTTP 400. It accepted ordinary schemas with `json_schema`. The CLI's `fm respond --schema file.json` had stricter requirements. Each object needed `title`, `x-order`, `required` and `additionalProperties`. Nested objects needed `$defs` and `$ref`.

For a browser UI, a page on port 8000 and the API on port 1976 are different origins. Chrome's preflight succeeded with 204 but the POST returned 403. I served the page and proxied `/v1/` and `/health` through the same loopback-only web server, then used relative URLs in the page.

## Why I cap generation and validate every response

A local text classification demo needed a title, one to five tags and a sentiment. The first uncapped request ran for over three minutes and ended with `500 The session's transcript exceeded the model's context size.`

Setting `max_completion_tokens` to 600 brought all five browser requests down to about 9.5 seconds or less. Four hit the cap. Two of those four returned JSON that parsed successfully but lacked `title`, even though the schema required it.

### Isolating the schema change

I kept the prompt fixed and tried smaller schemas against `fm serve` on macOS 27.0 in September 2026. These probes had a 150-token cap.

| Fields in order | Completion tokens |
| --- | ---: |
| title, sentiment | 17 |
| title, tags | 37 |
| tags, sentiment | 31 |
| title, tags with one to five items, sentiment | 150 |
| sentiment, title, tags | 57 |
| title, tags without array bounds, sentiment | 45 |

Removing `minItems` and `maxItems` gave a short answer while preserving the three fields in their original order. That's the first change I'd try again. The measurements don't establish a general rule about property order.

### Checks to keep in the caller

For this demo I'd ask for an array of strings and check the business rules after parsing. The example assumes a non-streaming response from `/v1/chat/completions` and the same token limit used in the request.

```js
function readClassification(response, limit) {
  const choice = response.choices[0]
  if (choice.finish_reason === "length" ||
      response.usage?.completion_tokens >= limit) {
    throw new Error("Classification reached the token limit")
  }

  const result = JSON.parse(choice.message.content)
  if (typeof result?.title !== "string" || !result.title.trim() ||
      typeof result.sentiment !== "string" ||
      !Array.isArray(result.tags) ||
      result.tags.length < 1 || result.tags.length > 5 ||
      !result.tags.every(tag => typeof tag === "string")) {
    throw new Error("Invalid classification")
  }
  return result
}
```

Keep the generation limit even if the browser has a timeout. In this trial the server log showed generation continuing after the client disconnected.
