# How I show teammates a change that has no screen to record

A customer pays once and gets two receipts. We fix the retry logic. What do I show at the next team meeting? The checkout screen looks exactly the same.

That's a fictional example of a problem I kept running into. I'd shipped something useful and the best evidence was buried in code, test output or a build log. I wanted to give a coding agent a few words about the change and get back a short clip I could share with teammates. I've since used that workflow for real internal promos.

[Download the ten-second example with its source](receipt.zip). Watch the event ID when the second delivery comes in. Both versions receive the same retry. Only one sends a second receipt.

## The request I'd give the agent

```text
/showcase Explain the receipt fix to support and engineering.
Show what happens when the same payment event arrives twice.
Make it understandable with the sound off.
```

The important part of the skill is what happens between that request and the first frame. The agent can read the implementation and reproduce the behaviour. I don't want to spend my afternoon turning the diff into a storyboard just to get a video made.

For this example I'd ask it to find the handler and a test that delivers the same event twice. Count the resulting emails before and after the change. Then decide what the viewer should see.

| Question | What goes into the clip |
| --- | --- |
| What stayed the same? | One payment, the same event ID on both deliveries. |
| What used to happen? | A second receipt appeared in the inbox. |
| What changed? | The retry still arrives. The second email never appears. |
| What would be misleading? | Showing a second charge or promising that no email can ever be duplicated. |

Here the second inbox makes an absence visible. Both sides start with one receipt. When the retry arrives I keep the first receipt on screen and put an “Already handled” marker where the duplicate would have appeared. A viewer can see the difference even if they have never heard of idempotency.

The clip illustrates a scenario. It doesn't run a payment system or prove a particular fix. For an actual release I'd put the test or trace behind each claim in my working notes. A ticket is useful for finding out why someone wanted a change. I check what actually shipped against the code and running app.

## How the workflow changed

My first version in October 2026 was a handoff between two Claude sessions. Claude Code could inspect the project and prepare the assets. A fresh Claude chat on the web could build the video in Claude Motion. I zipped up a small folder to carry the facts and timing across.

I tried a silent promo, a narrated one, a clip about CI changes and a 22-second end-to-end test. The CI clip taught me to be precise about who would mix the sound. In the version I used, Motion could compose music but couldn't import my narration as an audio track. Asking it to embed the finished soundtrack took me out of the editable Motion workflow.

What worked for the narrated test was to generate the voice first, give Motion the timings, export its MP4 with music and upload that export back into the conversation for the final voice mix. For a silent clip I could stop at the export.

The version I use now takes the job all the way to an MP4 locally. It builds a web page, asks Chrome for a specific frame and pipes the frames into FFmpeg. Narration can still come from a hosted voice service. The useful separation survived the move to one session. I settle **what has to be true and when it must happen** and leave the visual treatment open.

## A brief worth keeping

Here is a shortened template I can use in either workflow. If a second agent will pick up the work, I save this as `HANDOFF.md` beside the approved assets. Otherwise it doubles as a check before I render.

```text
Audience and viewing conditions
Who will watch? What should they be able to explain afterwards?
Will someone present it live, or will it play muted in a team chat?

Evidence
Before and after, using the same input.
For each claim, point to a test, a log or a reproducible screen.
List anything unmeasured, unreleased or still uncertain.

Story
Write the opening line, the moment that changes the outcome and the takeaway.
Name what must be visible in the first frame.
Choose a few words or actions the picture must match.
Leave the remaining cuts and composition to the person or agent making it.

Assets
List approved screenshots, fictional data, diagrams, fonts and credits.
Include the final narration, word timings and pronunciation notes if voiced.
Say which visuals are illustrative and which are actual captures.

Delivery
Who renders, who mixes audio, who listens, and where will it be shared?
```

I keep a separate `dont-claim.md` while investigating. It often saves more editing than the script. A build that ran faster once can support a comparison of those two runs. It doesn't establish a percentage improvement for every developer.

For a product walkthrough I capture real screens with fictional data and keep the same names and counts throughout. For a backend change I prefer a small diagram or a replay of one event. Either way I review the package for customer information, local paths, credentials and assets that need attribution before it leaves the project.

## Make the picture follow the voice

For a short narrated promo I prefer one continuous take. The ElevenLabs `POST /v1/text-to-speech/{voice_id}/with-timestamps` endpoint returned character timings. Grouping characters into words gave me a start and end for each word. I added the audio lead-in to those times so zero meant the same thing in the audio and video.

Suppose the narration says “The sender retries the same event.” The repeat should land on “retries”. Here is a simplified way to pick the first frame at or after that word.

```js
const words = [
  { text: "sender", start: 3.52 },
  { text: "retries", start: 4.01 }
]
const fps = 30
const retry = words.find(word => word.text === "retries")
const retryFrame = Math.ceil(retry.start * fps) // 121
```

In a longer script I look up the word inside its section so a repeated word doesn't select the wrong occurrence. A new take gets new timings. If a musical accent disagrees with the narration, I move the music. In one early brief I pinned down fifteen visual events and ended up prescribing practically every shot. A few essential cues worked better.

A slow team explainer needs more breathing room than a promo. In the later skill I flag sections above 2.2 words per second and gaps under a second between features for that format. Measure the actual take. A pause tag in the script doesn't guarantee a particular silence.

## Render any frame on demand

The [example page](receipt.html.txt) uses a hand-timed sequence because it has no narration. The retry starts at four seconds and the takeaway appears at seven. The key design decision is that `renderAt(t)` computes the complete picture from elapsed seconds. It must be possible to jump from second eight back to second two and get the original picture again.

```js
function reveal(element, t, start) {
  const p = Math.min(1, Math.max(0, (t - start) / 0.32))
  element.style.opacity = p
  element.style.transform = 'translateY(' + 15 * (1 - p) ** 3 + 'px)'
}
```

A CSS transition running on its own clock would keep moving while Chrome took a screenshot. A slow capture would then change the animation. With explicit time I can take as long as I need to produce each frame.

The [Python renderer](render.py) uses Playwright and FFmpeg. Its inner loop is the whole idea.

```python
for frame in range(duration * fps):
    page.evaluate("t => window.renderAt(t)", frame / fps)
    encoder.stdin.write(page.screenshot(type="jpeg", quality=94))
```

To try it, extract the ZIP and run these commands in that folder with Python and FFmpeg available. The renderer refuses to overwrite a file, so keep the included clip under another name.

```bash
mv receipt.mp4 original.mp4
python -m pip install playwright
python -m playwright install chromium
python render.py
```

I rendered the example at 1280 × 720 and 30 fps. Try changing `retryAt` from four to six seconds in the page. Watch how little time remains to understand the difference before the final caption changes. This is why I like being able to revise the timing before committing to a long render.

## What I check before sharing

I inspect frame zero, the frames immediately before and after each important change, and a contact sheet of the finished video. A caption can be perfectly synchronized and still cover the one number I wanted someone to read.

```bash
ffmpeg -i receipt.mp4 -vf "fps=1,scale=384:-1,tile=2x5" -frames:v 1 sheet.jpg
```

For narration I check that the first word hasn't shifted in the mix and the final duration matches the padded voice track. My starting targets were music 12–15 LU below speech during talking, roughly −14 LUFS integrated for the finished clip and a true peak below −1 dBTP. Have a person listen to the whole thing, especially where two takes meet.

The last check is simple. Play the clip muted and ask a teammate what happened. If they think the customer was charged twice, the video needs another edit.
