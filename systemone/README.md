# Classifying pull requests locally with Ollama System One

I wanted to know when a dedicated decision model was worth keeping on a 32 GB Mac. My best reason was having several questions about the same long document. For a single routing decision I would still ask one direct question.

On 54 pull requests, `d1:2b-nvfp4` and `qwen3.8:27b-nvfp4` both picked the expected area 44 times. D1 took a median of 412 ms and occupied about 1.8 GB. Qwen took 6.7 seconds and occupied about 20 GB. With an IDE and containers already running, that difference mattered more to me than the score alone.

These are December 2026 measurements on an Apple M5 with 32 GB, macOS 27.2.1 and Ollama 0.40.19. The [benchmark tables](measurements.txt) preserve the aggregate results. The original pull requests and CI logs are private.

## Ask for a decision

`POST /v1/systemone` takes one shared `state` and named questions. Here is a synthetic example with a change that touches two areas.

```bash
ollama pull d1:2b-nvfp4
ollama show d1:2b-nvfp4
curl -sS http://localhost:11434/v1/systemone \
  -H 'Content-Type: application/json' -d '{
    "model": "d1:2b-nvfp4",
    "state": "Add a refund reason column to payments and show it on invoices.",
    "questions": {
      "migration": {
        "type": "noul",
        "instructions": "Does this change require a database schema change?"
      },
      "area": {
        "type": "choice",
        "instructions": "Which area owns the main change?",
        "criteria": {
          "payments": "Charging and refunding transactions",
          "invoices": "Generating and displaying invoices"
        }
      }
    }
  }'
```

The spelling `noul` is intentional. Read `answers.migration.noul` as the model’s probability of true and `answers.area.choice` as the selected key. A `score` question instead takes an ordered array of criteria and returns a weighted average of their indices. For a numeric alert threshold, use a comparison in code.

Check the loaded context before debugging the prompt. D1 loaded at 32,768 tokens despite a 128,000-token architectural limit. Another model, `tev1`, shipped with `num_ctx 2048` and rejected large inputs with HTTP 400. A derived model can raise that limit. The API separately rejected text and schema over 64 KiB with HTTP 413. Raising the context cannot fix that.

## Measure the task you actually have

I gave the models PR titles and descriptions and used changed paths to assign labels. A path under `db/migrate/` counted as a migration. The dominant domain directory supplied one of eight routing labels. These are proxies. A PR can require a migration that the author forgot to include.

| Test | D1 result | What changed the decision |
|---|---:|---|
| Migration, 35 positives and 35 negatives | 69/70 | At the original prevalence of about 3%, always saying no would already score 97%. |
| Routing, matched text subset | 44/54 | `qwen3.5:4b` got 45/54. One extra correct answer is weak evidence for choosing a larger model. |
| Same routing cases as screenshots | 41/54 | Median latency rose from 412 to 1,609 ms. Keep the text when available. |
| CI failure category, six choices | 26/42 | `pplx-decider-flash:4b-nvfp4` got 39/42. Shortening D1’s log window cut its score to 13/42. |

The routing subset was selected so the inputs could also be shown as screenshots. Do not extrapolate that score to arbitrary long PRs. Keep the same examples across models, record rejected inputs separately and count them as failures when estimating end-to-end coverage.

## Batch independent questions

For one 5,705-character PR I varied the number of distinct yes/no questions in the same request.

| Questions | Reported input tokens | Total ms |
|---:|---:|---:|
| 1 | 1,423 | 4,335 (cold) |
| 2 | 1,447 | 1,433 |
| 4 | 1,493 | 1,556 |
| 8 | 1,590 | 1,624 |
| 16 | 1,787 | 1,802 |
| 32 | 3,569 | 3,397 |
| 64 | 7,138 | 7,045 |

From two to sixteen questions, elapsed time rose only 26%. Beyond sixteen the reported token count roughly doubled with each doubling of questions. I would benchmark that boundary again on a new runner. The cold first call is a poor baseline.

Sixteen separate `/api/chat` calls to `qwen3.5:4b` took 64.2 seconds. The roughly 36× difference compares two ways of making requests. I did not measure one chat prompt returning all sixteen answers.

Splitting **one** routing choice into eight independent yes/no questions hurt accuracy. D1 dropped from 79.3% to 76.7% in that trial. Several useful facts about a document are worth batching. Competing labels belong together in one `choice`.

## Decide when to ask a person

A sharp probability distribution can still select the wrong answer. I tried asking a binary question twice, once positively and once with its logical complement. Keep the positive answer and flag cases where both answers say yes or both say no.

On a recruiting classification task D1 gave complementary answers on 96 of 150 examples. It got 95 of those right. Among the other 54 it got 48 right. Reviewing disagreements would therefore catch six of seven mistakes at the cost of reviewing 36% of the queue. Compare that cost with the cost of a misrouted item.

Test the negative question separately. “Does the schema stay completely unchanged?” is a closer opposite of “Does the schema change?” than “Are table structures unchanged?” An index can change without changing the columns. A loose opposite reversed the signal in one trial.

Thresholds matter too. On the balanced migration sample `tev1-32k` scored 67% at 0.5 despite an ROC AUC around 0.993. Moving the threshold to 0.13 gave about 96% on that sample. Tune on a development set and evaluate separately before adopting a cutoff.

## The control that caught a mistake

On 200 PRs D1 routed 78% correctly from plain title and body and 76% from a JSON envelope. My supposed metadata-only control still got 62%, far above the 32% majority baseline. I had left the title in the payload. The control measured the value of a one-line summary, so I renamed it and separated out a numbers-only case.

For a repeat I would first write down the expected baseline, inspect one serialized input per variant and keep a fixed evaluation set. That quick check saved me from crediting the model with inferring the subject of a change from numbers alone.
