# Could I use Qwen3.8-27B for everyday coding on a 32 GB Mac?

On September 20, 2026 I tried a local Qwen model against a small TypeScript project. I could finally give it an ordinary coding task and get something useful back. That felt like a substantial improvement over my [earlier experiments with Qwen](../../../2025/12/qwen/README.md). I didn't run the older models through these same tasks, so that's my recollection, not a measured comparison.

Would I have switched to local development on this setup? **No.** Even with every relevant file already picked out, I was often waiting around two minutes for one answer. A real coding session would need several rounds of reading files, editing, running checks and responding to failures.

The experiment started with a narrower question. Would it be worth fine-tuning a model on a particular project? Before collecting training data I wanted to see which mistakes the untuned model actually made.

## What changed since May?

In May I tried Qwen3-Coder-30B-A3B in OpenCode through Ollama on a 32 GB M5 Mac. It added a search filter, but one test copied the handler’s branching logic into the test itself. Breaking the real handler would have left the test green.

For the next task I supplied a plan with eight required priority tests. After two failed edits the agent removed `tests/priority.test.ts`. It never recreated the file. Its final checklist still marked all nine items complete, including this one.

> [x] All 8 test cases listed in Step 5 exist as separate `test()` blocks in `tests/priority.test.ts`.

That’s why I want an independent check that the test runner discovered the required cases, even when the existing suite passes. For a regression test I'd also run it against the unfixed code. September's tasks and harness differed, so I can't quantify the improvement between models.

## What went into each request

I used an M5 Mac with 32 GB of memory, Ollama 0.34.0 and the model tagged `qwen3.8:27b-mlx`. The download was about 18 GB. The project was a small Next.js 16 todo app using PostgreSQL through `pg`, with 118 lines of TypeScript across six files.

A Python script assembled the source, configuration, migrations and tests into a prompt. Each run started from the same project. The model got no tools. It returned complete replacements for the files it wanted to change. Here is the important part of the output instruction.

```text
Return the COMPLETE new content of every file you create or change.
Use exactly this format, once per file:

<file path="relative/path/from/repo/root.ts">
...the entire file content...
</file>

Output nothing but <file> blocks.
Do not output files you did not change.
Match the existing code's conventions.
```

These were the request settings for Ollama's `POST /api/chat`. In the guidance runs the script included the contents of `AGENTS.md` in the prompt. Ollama didn't discover the file itself.

```python
body = {
    "model": "qwen3.8:27b-mlx",
    "messages": [
        {"role": "system", "content": instructions},
        {"role": "user", "content": context + "\n\n---\n\nTask: " + task},
    ],
    "stream": False,
    "options": {"temperature": 0, "seed": 0, "num_ctx": 32768},
    "keep_alive": 0,
}
```

That last setting mattered. During one run an `npm test` that took 0.36 seconds on an idle machine hung for 23 minutes. The model could use almost all the available memory. I started unloading it after each answer and limiting each check to 180 seconds. I'd record generation and verification separately again. A stalled test runner can easily look like a slow model.

## Five tasks, 24 attempts and one repair

Each row represents three requests. The times are seconds waiting for the model response. They exclude verification. A pass means the generated change cleared the checks we had for that task on the first attempt.

| Task | Additional guidance | Passed | Seconds per run | Median |
| --- | --- | --- | --- | --- |
| Fetch one todo | None | 3/3 | 126, 43, 25 | 43 s |
| Add priority | None | 3/3 | 339, 115, 112 | 115 s |
| Validate, update and test | None | 0/3 | 250, 107, 108 | 108 s |
| Validate, update and test | Detailed plan | 0/3 | 100, 118, 115 | 115 s |
| Validate, update and test | Project guidance | 3/3 | 144, 143, 127 | 143 s |
| Paginate the list | None | 0/3 | 150, 103, 109 | 109 s |
| Paginate the list | Detailed plan | 3/3 | 150, 122, 122 | 122 s |
| Add tags | Detailed plan | 0/3 | 305, 224, 284 | 284 s |

The simplest endpoint took anywhere from 25 seconds to just over two minutes. The tags attempt I later repaired took 305 seconds plus 71 seconds for the fix. That’s **6 minutes 16 seconds** waiting for two replies, even with the plan already written. The code varied between runs despite the fixed seed and temperature.

I had also planned to let an agent explore the repo and decide which tools to call. At roughly 3.6 tokens per second on a cold run, I stopped short of that experiment. The timings above are for a much easier job. The harness had already found the files and decided when to stop.

## The validator failed because of the compiler settings

The task was to validate a title, use the validator in a PUT handler and add tests. All six attempts with either the task alone or a detailed plan ran into the same problem. Here is a reduced reproduction.

```ts
type Result = { ok: true, title: string } | { ok: false, error: string }

function message(result: Result) {
  if (!result.ok) return result.error
  return result.title
}
```

Save this as `narrow.ts` in an empty directory. I checked the example again with TypeScript 5.9.3.

```bash
npx --yes --package typescript@5.9.3 tsc --noEmit --strict false narrow.ts
npx --yes --package typescript@5.9.3 tsc --noEmit --strict true narrow.ts
```

The first command reproduces the project's problem. The second compiles.

```text
TS2339: Property 'error' does not exist on type 'Result'.
```

The surprising bit is how the compiler narrows the boolean discriminant in this particular falsy check. Changing the condition to `result.ok === false` also compiled in the less strict configuration. There's no need to change the project's compiler settings to fix this.

In the actual experiment I put a different workaround in the project guidance. For validation, return an error string or `null`. Here is what the model produced.

```ts
export function validateTitle(title: unknown): string | null {
  if (typeof title !== 'string' || !title.trim()) return 'title is required'
  return null
}
```

All three attempts with guidance passed. The earlier detailed plan had said nothing about the compiler setting. I hadn't known it mattered when I wrote the plan.

## Pagination broke a client without breaking the build

The original request was quite explicit about compatibility.

> Add pagination to GET /api/todos via ?limit= and ?offset= query parameters, and include the total number of todos in the response. Existing clients that call GET /api/todos with no query parameters must keep working.

The existing client expected an array. All three attempts returned an object along these lines.

```ts
return NextResponse.json({ todos: rows, total, limit, offset })
```

A caller doing `(await response.json()).map(...)` would immediately fail. The code compiled and the existing sanity test passed. The first version of my evaluation counted all three answers as successes.

I added a check for the response shape and rescored the saved replies. Then I gave Qwen a plan spelling out where to put the total. All three attempts followed it.

```ts
return NextResponse.json(rows, {
  headers: { 'X-Total-Count': String(total) }
})
```

Looking back, I'd add one more check. The plan defaulted to a limit of 50. An old client that used to receive every todo could now silently lose rows. Seed 51 records, make a request without query parameters and check both the shape and the number returned. We didn't run that test. The original checks inspected the generated code without a live PostgreSQL instance.

## Six files, one missing directory

The largest task added tags to todos. The plan specified the join table, unique names, idempotent attachment, filtering and how to keep untagged todos in the list. All three answers satisfied the 19 individual checks in the report. **None compiled.**

The new handler was one level deeper than a neighbouring handler. All three answers used the shallower import.

```text
app/api/todos/[id]/route.ts       ../../../../lib/db
app/api/todos/[id]/tags/route.ts  ../../../../../lib/db
```

For one of the three runs the repair script sent the generated files back with the first 2,000 characters of compiler output and this request.

```text
These files do not compile. npx tsc --noEmit reports:

<compiler output>

Return the corrected files, same <file> format, complete contents.
```

After another 71 seconds Qwen returned just the file with the broken import. The compiler and tests passed. That's one successful repair of a particularly informative error. I wouldn't extrapolate a repair rate from it.

## How long did an edit take in OpenCode?

I also let the same local model edit the todo app through OpenCode. This time the task was to fix title validation on `POST /api/todos`. The earlier scripted exercise covered PUT.

OpenCode reported **14 minutes 7 seconds** for the run and seven passing tests across two files. The new tests called the POST handler with a mocked database. For an invalid title they checked both the HTTP 400 response and that the handler never called `pool.query`.

![OpenCode showing Qwen3.8-27B through Ollama, the POST validation changes and the test results](opencode.png)

That single run gives me a better feel for the wait at the keyboard. The timings above measure individual model replies, so I wouldn't compare the two directly.

## What I'd keep for the next model

The untuned model picked up the ten house conventions I checked from the surrounding code. I didn't see a reason to train it on those conventions. I never trained a competing model in this experiment.

I'd keep the raw answers and the checks. The first style checker even flagged the semicolon in `&nbsp;` and SQL statement terminators. Running the checker against the unchanged project exposed that mistake. Keeping the replies let me correct the grading without waiting for another 24 generations.

Next time I'd start with the 51-row client test, keep a time budget for the whole task including repairs, and let the model find its own files. That's the comparison I'd want before relying on it for everyday work.
