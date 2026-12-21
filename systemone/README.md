# When to use Ollama System One for local classification

I used pull requests and tickets because I had realistic text to test with and could derive labels from other records. The question was broader. Given a document on a 32 GB Mac, when would I use a dedicated decision model instead of prompting a general language model?

D1 was most useful when I wanted several independent facts about the same input. When I needed one category, I got better results asking for that category directly than asking a yes/no question for each candidate.

On 54 pull requests, `d1:2b-nvfp4` and `qwen3.8:27b-nvfp4` both picked the expected area 44 times. D1 took a median of 412 ms and occupied about 1.8 GB. Qwen took 6.7 seconds and occupied about 20 GB. With an IDE and containers already running, that difference mattered more to me than the score alone.

These are December 2026 measurements on an Apple M5 with 32 GB, macOS 27.2.1 and Ollama 0.40.19. The [benchmark tables](measurements.txt) preserve the aggregate results. The examples below use synthetic data. The private inputs are excluded.

## Ask for a decision

In `POST /v1/systemone`, `state` is the evidence and `questions` defines what to extract. The state can be text, a JSON object or an array. Up to 64 questions share it. If a question depends on an earlier answer, make a second call.

```bash
ollama pull d1:2b-nvfp4
ollama show d1:2b-nvfp4
```

Here is the part of the Python harness I would reuse. This example sorts incoming repair messages and flags possible safety issues. Change the state and question definitions together when trying another task.

```python
import json
from time import perf_counter
from urllib.request import Request, urlopen

def decide(state, questions, model="d1:2b-nvfp4"):
    payload = dict(model=model, state=state, questions=questions, keep_alive="10m")
    request = Request("http://localhost:11434/v1/systemone",
                      data=json.dumps(payload).encode(),
                      headers={"Content-Type": "application/json"})
    start = perf_counter()
    with urlopen(request, timeout=120) as response:
        answers = json.load(response)["answers"]
    return answers, round((perf_counter() - start) * 1000)

questions = {
    "trade": {
        "type": "choice",
        "instructions": "Which trade should inspect this first?",
        "criteria": {"plumbing": "Water and drains", "electrical": "Power and wiring",
                     "other": "Another trade or insufficient information"},
    },
    "hazard": {"type": "noul", "instructions": "Does the report mention smoke or sparks?"},
    "impact": {"type": "score", "instructions": "How much use has been lost?",
               "criteria": ["Still usable", "Partly usable", "Unusable"]},
}
answers, ms = decide({"message": "Half the sockets stopped working after a spark."}, questions)
print(answers["trade"]["choice"], answers["hazard"]["noul"], answers["impact"]["score"], ms)
```

`choice` picks an option. The spelling `noul` is intentional. Its value is a probability, so treating any nonzero number as true would turn even 0.01 into a yes. `score` returns the weighted mean of the zero-based rubric indices. A score of 1 can mean certainty about the middle option or an even split between the extremes. Inspect `probabilities` to distinguish them. Use code for exact numerical rules.

For screenshots, keep a text `state` and add `images` to the payload with a list of raw base64 strings for PNG, JPEG or WebP. Omit the data URL prefix. All questions see the same images. The tested API limited the whole encoded request to 32 MiB.

Check the loaded context before debugging the prompt. D1 loaded at 32,768 tokens despite a 128,000-token architectural limit. Another model, `tev1`, shipped with `num_ctx 2048` and rejected large inputs with HTTP 400. A derived model can raise that limit. The API separately rejected text and schema over 64 KiB with HTTP 413. Raising the context cannot fix that.

## Repeat the experiment on a new task

Pick examples where the outcome can be checked independently. For repair messages, the trade that eventually fixed the problem might be a useful label. Keep the resolution and assignment history out of the input. Include ambiguous cases, compare with always picking the commonest trade and inspect the costliest mistakes individually.

Run the same examples through both models. Compare one batched request with a single structured chat response as well as separate calls. Record cold starts separately from warm latency. Count refused or oversized inputs so a model cannot win by skipping hard cases.

## What the original benchmarks showed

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
