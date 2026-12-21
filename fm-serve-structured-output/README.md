# When Apple's fm serve returns valid JSON with missing fields

A local text classification demo needed a title, one to five tags and a sentiment. The first uncapped request ran for over three minutes and ended with `500 The session's transcript exceeded the model's context size.`

Setting `max_completion_tokens` to 600 brought all five browser requests down to about 9.5 seconds or less. Four hit the cap. Two of those four returned JSON that parsed successfully but lacked `title`, even though the schema required it.

## Isolating the schema change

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

## Checks to keep in the caller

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
