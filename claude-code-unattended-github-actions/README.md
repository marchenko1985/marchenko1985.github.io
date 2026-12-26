# Run a long Claude Code task unattended in GitHub Actions

`"type":"result","subtype":"success"` in the stream of `claude -p` means that a turn has ended, not that the work is done. With background agents it may come while some of them are still running, and a wrapper which stops there kills them.

I did run a multi agent code review of a real pull request (9 files, ~600 lines) this way in December 2026: self-hosted runner, Claude Code 2.1.270, Sonnet. It took four attempts:

| attempt | what happened |
| ------- | ------------- |
| 1 | wrapper took first `result` for the end, 3 of 11 agents were still running, nothing posted |
| 2 | findings were lost after compaction, all nine reviewers started again, stopped by 45 minutes deadline |
| 3 | subscription quota, 429 after 16 minutes |
| 4 | review posted in ~19 minutes, but reviewers were not the ones I asked for |

## Wait for the agents

Use `--input-format stream-json` and keep stdin open. The stream has `background_tasks_changed` events with a list of agents which are still alive, and when one of them finishes, Claude starts next turn on its own (its `result` has `"origin": {"kind": "task-notification"}`)

So there are two different cases after `result`:

- agents are running - just keep reading
- nobody is running, but there is no review on GitHub - ask to continue

```python
import json, subprocess, sys

def run(args, prompt, is_done, trace_path="claude.jsonl", max_nudges=5):
    p = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)

    def send(text):
        p.stdin.write(json.dumps({"type": "user", "message": {"role": "user", "content": text}}) + "\n")
        p.stdin.flush()

    running, nudges = [], 0
    send(prompt)
    try:
        with open(trace_path, "w") as trace:
            for line in p.stdout:
                trace.write(line)
                event = json.loads(line)
                if event.get("subtype") == "background_tasks_changed":
                    running = event["tasks"]
                if event.get("type") != "result":
                    continue
                if event.get("is_error"):
                    raise RuntimeError(event.get("result"))
                if running:
                    continue  # agents still work, CLI starts a new turn when they report back
                if is_done():
                    return event
                nudges += 1
                if nudges > max_nudges:
                    raise RuntimeError("Claude keeps stopping without finishing")
                send("Nothing is posted yet. Continue, do not restart finished work.")
        raise RuntimeError("Claude exited before the work was done")
    finally:
        p.stdin.close()
        try:
            p.wait(timeout=15)
        except subprocess.TimeoutExpired:
            p.kill()
```

```python
run(
    ["claude", "-p", "--model", "sonnet", "--verbose",
     "--input-format", "stream-json", "--output-format", "stream-json",
     "--setting-sources", "project",
     "--strict-mcp-config", "--mcp-config", '{"mcpServers":{}}',
     "--permission-mode", "bypassPermissions"],  # 👈 only because runner is disposable
    "/review auto",
    is_done=review_is_posted,  # 👈 ask GitHub, not Claude
)
```

`review_is_posted` should look for a review of the pinned commit, by `github-actions[bot]`, submitted after the start. There is no deadline in the example, set `timeout-minutes` on the job.

> This is a shorter rewrite of what I had. I replayed recorded streams of all four attempts through it: it keeps waiting where the first wrapper gave up, fails on 429 and stops after the posted review. It was not run against live Claude

## Keep the transcript

Do not pass `--no-session-persistence` to anything long. Context was compacted seven times in attempt 2. The summary tells Claude to look for details in the session transcript, and there was no such file:

```text
ls: cannot access '.../config/projects/.../1daeeb6e-....jsonl': No such file or directory
```

So it honestly decided to do everything again. What I changed:

- removed the flag, temporary `HOME` is still fine, as long as it lives until the end
- asked to write findings and finished stages to a file as it goes, and told where that file is
- uploaded the stream and that file as artifacts with `if: always()`, otherwise there is nothing to look at after a failure

Attempt 4 was compacted three times and did not start over.

## Load project settings

`--setting-sources ""` is nice for a clean smoke test, but skills and agents of the repository are not registered, even if you are inside of the checkout. Use `--setting-sources project`

First event of the stream, `"subtype":"init"`, has `skills` and `agents` lists, fail right there if yours are missing.

Being registered does not mean being used. In attempt 4 all named reviewers were in the list, but Claude started all nine without `subagent_type`, so they were general purpose agents with prompts it made up, and approved the pull request. I noticed only because the script compares `subagent_type` of started agents with the required ones. That check ran after the review was posted, so better let Claude write a review to a file, and post it from the next step once checks are green.

## GitHub token

Built-in `GITHUB_TOKEN` with `pull-requests: write` is enough for comments and reviews, author is `github-actions[bot]`. What is not obvious:

- `gh pr comment --attach` (gh 2.106.0) does not work with it, even with `contents: write`, while the same command with my own login does. Upload screenshots as artifacts and link to the run

  ```text
  attaching files requires write access to the repository
  ```

- to see results of other checks it needs more permissions, I had none and got `Resource not accessible by integration`. `checks: read` and `statuses: read` should help, not tested
- rerun of a job keeps `github.run_id`, so put it into a comment as a hidden marker and look for it before posting. It worked for cancel and rerun, but it is not a lock, two parallel jobs may still post twice

## Shared checkout

Agents work in the same folder at the same time:

- one of them reverted a file to prove that a test fails without the fix, while others were reading it. Ask for a separate `git worktree` for such experiments
- tests with one database should go through `flock /tmp/db.lock ...`
- at the end Claude decided to clean up, switched to an old `master` and ran `git clean -fd`. Harmless on a disposable runner, but tell it that cleanup is not its job, and do not try this in a folder you care about

## Credentials

Runner does not need Claude login, only url and a key of a proxy, see TeamClaude in [Claude Code agents in GKE Autopilot](../claude-code-agents-gke-autopilot/README.md#teamclaude). If proxy has self-signed certificate, pass it via `NODE_EXTRA_CA_CERTS`.
