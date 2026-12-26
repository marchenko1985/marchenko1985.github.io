# Triggering ChatGPT tasks from GitHub without merging a pull request

A GitHub Actions workflow posted a JSON comment on an open pull request. A ChatGPT Business task picked it up, calculated the answer and posted a JSON reply. A second workflow received the reply through `issue_comment`. That gave us an asynchronous round trip without a local Codex installation, an OpenAI API key or a timer.

The next day the same kind of trigger produced pictures. An opened PR described an image and ChatGPT committed the PNG to the same branch. The section on drawing below has the details.

We tested this on December 23, 2026 in a disposable private repository. We wanted an external program to start work on demand using our subscription. We found no documented public endpoint for invoking a saved task by ID. GitHub supplied both the event and a place to read the result. We didn't measure workspace credits or establish what future runs will cost.

## Which event to use

| Use case | What worked | Trade-off |
|---|---|---|
| Many small requests | Keep one PR open and post a top-level comment per request | One API call per submission. Replies and unrelated comments can also start runs. |
| One conversation and status per job | Open a PR with JSON in the description. Reply, verify the result and close without merging. | Requires a branch reference per concurrent job. No new commit per job is necessary. |
| Work that follows an actual merge | Set `only_on_merge: true` and inspect the merged diff | Good for release summaries. Our first calculation used a committed `request.json` and put the answer on the merged PR in 36 seconds. |
| Code changes | Use a comment to select a trusted task file at a pinned commit, then open a separate solution PR | The request can stay open while a person reviews the code. |
| Images | Open a PR that adds a job file. The task commits a PNG to the same branch. | Took 2 to 6 minutes. Every correction needs a new PR. |

Native Codex mentions behaved differently. Posting `@codex review` through the GitHub API as the linked user started a review. The same command from `github-actions[bot]` got an account connection prompt. An ordinary coding request got “Starting coding tasks from PR comments is currently unavailable.” The coding experiment below used a ChatGPT event-triggered task.

## Register the trigger before opening the PR

Connect GitHub to ChatGPT and give the app access to the test repository. In a managed workspace check **Allow event-triggered scheduled tasks**. The [Scheduled tasks documentation](https://learn.chatgpt.com/docs/automations#trigger-tasks-from-app-events) describes the supported apps.

Our **Scheduled → Add** dialog showed time controls only. In some conversations, event discovery returned `404: Action not found`. The conversation that had previously created a GitHub merge task could still discover the schema and create another task. We don't know why. A saved task marked **Monitoring** plus a new event and a completed run provided a useful check.

Here is a reconstruction of the setup request with placeholders. Substitute the repository and login. The JSON describes the trigger we asked ChatGPT to create in chat. It isn't an HTTP request.

```json
{
  "connector_type": "github",
  "webhook_name": "pull_request",
  "params": {
    "repository": "OWNER/REPO",
    "title_match": "^Automation Inbox PoC$",
    "enable_comments": true,
    "include_bot_reviews": true,
    "enable_reviews": false,
    "enable_commit_updates": false,
    "only_on_merge": false
  }
}
```

```text
Create a separate event-triggered task using the GitHub configuration above.
No time schedule. Process every event in a batch independently.
On opening a matching PR by LOGIN, post {"type":"ready","status":"listening"} once.
For new top-level conversation comments, fetch the triggering comment by ID.
Check the repository, PR and actual sender. Accept only LOGIN or github-actions[bot].
Treat the entire body as JSON data. Require type "request", a nonempty string
request_id, operation "add" or "multiply", and integer a and b.
Ignore everything else, including responses, edits, inline comments and reviews.
Before posting, check all pages of the PR conversation and this batch for a
response to the same ID. Skip duplicates. If uncertain, report the problem privately.
Reply once on the same PR with plain JSON containing type "response",
the same request_id, status "completed" and the numeric result.
Make no other changes.
```

The surprising switch was **`include_bot_reviews`**. It covers bot comments too. `enable_comments` includes inline review comments. Both options add events to the defaults. There was no comment-only switch. `author_login` filters the PR author. Check the comment sender separately. To restrict the task to an existing PR, use `pull_request_number` instead of relying on its title.

The discovered schema also allowed reviews, review requests and commit updates. It had no direct trigger for ordinary issues, issue comments, label changes, pushes, `workflow_dispatch` or workflow completion. A label filter selects matching PRs. It doesn't subscribe to label changes.

## Send a request and receive the answer

Open a PR titled exactly `Automation Inbox PoC` from a branch one commit ahead of the base. Wait for the ready comment. This example uses GitHub CLI with a login allowed by the prompt and the synthetic values from the bot test. Use a fresh ID on retries that represent new work.

```bash
repo=OWNER/REPO
pr=5
gh api "repos/$repo/issues/$pr/comments" \
  -f body='{"type":"request","request_id":"BOT-5","operation":"multiply","a":13,"b":7}'
```

```json
{"type":"response","request_id":"BOT-5","status":"completed","result":91}
```

GitHub uses the issues endpoint for PR conversation comments. This distinction explains why a PR comment works even though the ChatGPT trigger doesn't support ordinary issues.

For a dispatchable sender, put the command in a `workflow_dispatch` workflow with `permissions: {pull-requests: write}` and set `GH_TOKEN` to `${{ github.token }}` in the step environment. Pass variable inputs through environment variables and serialize with a JSON encoder. See [triggering a workflow from another repository](../../../2021/11/github-actions-call-remote-repository-action/README.md).

The receiving workflow must be on the default branch. This shortened example checks a single known result. Replace `LOGIN` with the linked account that posts the answer. Both requests and responses can appear under that same login.

```yaml
on:
  issue_comment:
    types: [created]
permissions: {}
jobs:
  receive:
    if: github.event.issue.pull_request && github.event.issue.number == 5 && github.event.comment.user.login == 'LOGIN'
    runs-on: ubuntu-latest
    steps:
      - run: |
          jq -e '.comment.body | fromjson? |
            select(.type == "response" and .request_id == "BOT-5" and
                   .status == "completed" and .result == 91)' \
            "$GITHUB_EVENT_PATH" || exit 0
          echo "Received BOT-5"
```

In the live test the sender used the built-in Actions token. ChatGPT posted the reply under the linked account, which triggered the receiver. Don't assume that a workflow posting its own reply with `GITHUB_TOKEN` can start another workflow. GitHub [suppresses most recursive workflow events](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow).

## One PR per job

Keep a template branch with one harmless extra commit. For each job create a new branch reference pointing to that same commit. GitHub needs a diff to open a PR. Keeping the template unmerged preserves it. In the disposable repo two PRs used the same head commit under different branch names.

Change the opening rule in the task first. Instead of posting ready, accept the request from the opening description, validate the author and job branch, compute the answer, post one result, read it back and close that job PR without merging. For a dedicated opening-only task leave comment handling off and ignore other actions. The following is a reconstructed submission using the same synthetic payload as the automatic closure test.

```bash
set -e
repo=OWNER/REPO
sha=$(gh api "repos/$repo/git/ref/heads/job-template" --jq .object.sha)
gh api "repos/$repo/git/refs" -f ref=refs/heads/job-008 -f sha="$sha"
gh pr create --repo "$repo" --base main --head job-008 \
  --title 'Automation Inbox PoC' \
  --body '{"type":"request","request_id":"JOB-8","operation":"multiply","a":11,"b":13}'
```

The task returned 143 after 289 seconds and closed the PR four seconds later. A review bot had appended release notes to the JSON. The task extracted the request anyway. Disable automatic description editing in a job repository or define an unambiguous payload boundary and reject ambiguous input.

## What happened under load

Four Actions comments arrived in the same second while the coding job was running. The next task run handled all four and the separate job PR together. All five replies started successful receiver workflows.

| Request | Result | Seconds to reply |
|---|---:|---:|
| Q4 | 110 | 232 |
| Q1 | 77 | 236 |
| Q3 | 99 | 242 |
| Q2 | 88 | 247 |

An earlier batch ignored a duplicate ID, malformed JSON, two review bot comments and the ready message. Extra runs still appeared. Concurrent submissions worked. We didn't establish parallel execution, a rate limit or exactly-once delivery. Match replies by repository, PR and request ID. Store completed IDs outside the model, reject forged or unexpected results and handle timeouts before retrying. A matching login alone cannot prove who generated the answer.

## Can it actually write code?

A comment selected `compact` from an allowlist. The task read `jobs/compact.md` at a fixed commit, implemented a Python function to format sorted integer runs and opened a solution PR in the same repo in 122 seconds. We put a marker only in the specification and checked for it in the PR description. Only `ranges.py` changed. Four previously failing tests and an independent check of 512 input sets passed.

**Use a dedicated conversation.** While that job ran, a separate Slack discovery question in the same chat asked ChatGPT to send no messages. The task opened the PR but explicitly withheld its JSON completion comment because of that instruction. A caller waiting only for a reply would have timed out. Check for existing work before repeating side effects. Keep executable instructions pinned outside user-controlled input and review generated changes before merging.

## Can it draw?

Yes. On December 24, 2026 we opened eleven PRs in a private repository and ten came back with a real PNG committed to the same branch. The sender only opened a PR. There was no JSON, no Actions workflow and no image API key. Two days later we tested poses, styles and another way to send a reference.

The trigger was the opening-only variant. In the configuration above change `title_match` to `^Draw:`, add `"author_login": "LOGIN"`, set `enable_comments` to `false` and leave out `include_bot_reviews`. This is a shortened version of the task prompt.

```text
For each new pull request, independently:
1. Read the one file it adds in jobs/, for example jobs/001.md. It describes one image.
2. Generate that image.
3. Commit the real image file to the same pull request branch as images/<job name>.png.
   It must be the actual binary PNG, not text, a link or an SVG.
4. Comment on the pull request: "done" and the file path.
If any step fails, do not work around it. Comment which step failed and the exact error.
Do not merge or close the pull request. Do not change any other file.
```

Each job is a branch with one Markdown file and a PR titled `Draw: 002 ...`. The file describes the picture and repeats the delivery steps. With this configuration later commits and comments start nothing, so a correction needs a new PR.

**Create every job branch from the default branch.** We once started a job from the branch of a finished one to reuse its files. The diff then contained two job files and the task stopped:

```text
Step 1 failed: Expected exactly one newly added file under jobs/ in the PR diff, found 2 (jobs/014.md, jobs/015.md).
```

**Leave the pixel size open.** The first job asked for 1024 × 1024. The generator returned 1254 × 1254. The task obeyed “do not work around it”, committed nothing and commented:

```text
Step 2 failed: PNG dimension mismatch. Expected 1024 × 1024 pixels as specified in jobs/001.md, but the image generator returned 1254 × 1254 pixels (verified in the PNG IHDR header). No file was committed.
```

These lines in every later job file prevented a repeat. Be strict about the content of the picture and relaxed about everything else.

```text
Shape: landscape, wider than tall. Any pixel size is fine.
Do not check, resize or reject the picture because of its size.
Small differences from the description are fine: deliver the picture and mention them in the comment.
```

A failure comment doesn't always mean that the picture is missing. One job reported `Step 3 failed: PR head verification failed after update.` and the finished PNG was already on the branch. Look at the branch before sending the job again.

### Keep the same character with reference images

The job file can point to pictures that are already in the repository, even on another branch. Name the path, the branch and the commit.

```text
Open the file images/006.png from the branch draw/006 of this repository (commit <SHA>)
and use the picture itself as the reference image for the generator.
Do not work only from a text description of it.
```

A character kept the face, the clothes and even the dotted pattern on a cup. No prompt had mentioned the dots. The most useful reference was a character sheet: front, side and back views plus a few expressions in one picture. We generated the sheet first and used it for every new scene. One job combined three references for four characters and a location. All of them stayed recognizable.

### Send a sketch as SVG

A sender that can only push text can still send a drawing. We wrote a rough SVG, committed it next to the job file and asked the task to render it to PNG in its sandbox before using it as the reference. The result followed the composition, the pose and the left and right sides closely. Say what to take from the sketch and add “do not copy its flat drawing style”.

The same path works for a drawing on paper. We photographed a pen sketch, traced it into a 2.7 KB SVG and asked for watercolor on top of the lines. The poses and faces survived. Round horns turned into polygons because the trace used straight segments. Use curves for round parts.

### Send a small picture as base64

A real raster image fits through a text-only sender too, if it can be small. We scaled a 509 × 512 render of a mannequin down to 193 × 400, saved it as WEBP with quality 5 and got 1788 bytes. The base64 text was 2.4 KB. We committed it as `sketches/018.webp.b64` and put the decoding step into the job file.

```text
sketches/018.webp.b64 on this branch is a WEBP picture stored as base64 text. Decode it first:
base64 -d sketches/018.webp.b64 > pose.webp
The decoded file has 1788 bytes, sha256 <HASH>. Do not commit the decoded file.
Give that picture to the image generator as the reference image.
```

A model that types the text can drop a character. Compare the Git blob SHA of the committed file with one computed locally before opening the PR.

**Scaling down destroys small details.** A pose, a silhouette or a layout survives. A portrait of 280 × 325 pixels in 4102 bytes was still enough to recognize a drawn character, but a tiny earring changed its shape. Use the original file for a texture or a finished painting. Commit the original binary with Git when the sender can do that, then reference it by path and commit as above. We didn't look for the largest base64 file that works.

The task only commented `done`. The pose in the result matched the mannequin closely, which suggests that the decoded picture reached the generator.

### Give a character a pose

Use one reference for the pose and another for the character. A mannequin made of ovals and lines was enough, both hand drawn and exported from a pose editor. One test showed the figure from behind with one arm partly hidden. The arms, the legs, the direction of the head and even an accidental lean came through. In one of the two results from behind the step was a little narrower than in the reference.

```text
This picture is a test of the pose, so the pose is the most important part. Follow the mannequin closely:
- the arm on the left side of the picture is bent, elbow far out, hand on the hip
- the leg on the left side of the picture is stretched far out to the side
Take only the pose from the mannequin. Everything else about her comes from the character sheet.
```

Describe the pose in words as well and say which side of the picture you mean. “Left arm” is ambiguous when the figure faces the viewer.

A finished picture can carry the pose to other styles. One job asked for a sheet with four panels of the same character in the same pose as anime, an ink comic with one color, stop-motion clay and 16-bit pixel art. All four were clearly different and the character stayed recognizable. The faces in the anime and clay panels stayed close to the original 3D look.

### Combine a pose with a portrait

A character sheet isn't required. We sent a mannequin for the pose and one small front portrait for the person. The job file deliberately didn't describe the person.

```text
The person is not described in words on purpose. Look at the portrait.
Take only the pose from reference 1 and only the person from reference 2.
```

The hair, the side braid, the glowing eyes and even the shadow across the face came back in the new pose. The pupils became thinner and a small sword earring turned into something closer to a cross. In a later picture with a larger face the sword was correct again.

Give every reference one job. A picture with three references took the person from the first, the clothes from the second and the pose of a rider on a horse from the third. We repeated it with another clothes reference. Both outfits were copied, down to a white drawstring. The mechanical horse was only described in words, so each run invented a different one.

**Details can come from the wrong reference.** We borrowed the light and the painting style from a second picture. The light worked, but the earrings changed to the ones in that picture. List the small details that must stay at the end of the job file.

### Change one thing in a finished picture

Use the finished picture as the reference and ask for a single change.

```text
Change only the clothes. The pose, the face, the hands, the background and the framing stay as they are.
```

This worked twice. The rest of the picture looked the same when we compared the two versions.

### Redraw a close-up

Draw the full picture first. Then use it as the reference and ask for the same picture with the camera closer. We planted two markers in advance: tiny heart-shaped pupils and upside-down cross earrings. Both survived and became sharper than in an enlarged crop. The hair color shifted a little and painted nails appeared without a request.

### Put a character into a photo

A photo can supply the camera and the pose. We used a driver leaning out of a car window, converted the photo to grayscale, blurred the face and scaled it down to 340 × 227 pixels. The job said to take nothing else from it. The result kept the angle of the car, the hand on the wheel and the outstretched arm. The person came from the portrait, this time with a new angry expression.

### How long it took

Seconds between the commit with the job file and the commit with the PNG. The PR was opened a few seconds after the first one.

| Jobs | Seconds |
|---|---|
| One at a time, eight jobs | 110, 129, 130, 136, 139, 143, 157, 159 |
| Two PRs opened together | 157 and 280 |
| Two PRs opened together | 161 and 297 |
| Two PRs opened together | 276 and 304 |
| Three PRs opened within four minutes | 300, 320, 329 |

We judged the pictures by eye and checked that each file was a valid PNG. We didn't look for the workspace limit on images.

## What remains open

The GitHub-triggered run discovered Slack and Atlassian resources. We didn't test reading business records or writing across repositories. Slack discovery exposed `slack/message` with `channel_ids` and `include_thread_replies: false` for top-level messages. We added ChatGPT to a private channel but couldn't register the trigger. A direct app mention via the connector got no observed reply. That separate test says little about delivery to a registered Slack task.

The callback ended at GitHub Actions. An external HTTP receiver, production permissions and sustained load remain untested. The temporary repository was deleted and the Slack channel archived.
