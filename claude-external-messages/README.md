# Sending a message to Claude Desktop from a script

Could a script start a conversation with Claude, get the first answer while I'm away and leave the conversation in my sidebar so I can take over? A GitHub review or a Sentry issue could trigger it. I wanted to see how little I needed to wire up before involving either service.

On macOS, opening this link got me halfway there.

```bash
open 'claude://code/new?q=Summarize%20the%20test%20failure'
```

It filled the composer. Nothing ran until I pressed Enter.

## Let the CLI take the first turn

The trick was to choose the session ID myself. Run this from the project directory in a trusted checkout.

```bash
set -e
id=$(uuidgen | tr 'A-Z' 'a-z')
printf 'Session ID: %s\n' "$id"
printf '%s\n' 'The pricing test expected 90 and got 100. What would you check first?' |
  claude -p --session-id "$id"
open -g "claude://resume?session=$id"
```

The CLI answered first. Desktop imported the transcript into the Code tab in the correct folder, and I could continue typing there. On my Mac, `-g` kept the window in the background but still changed the selected conversation inside Claude.

For automation I'd save the lowercase UUID alongside the event or task ID. Picking the most recent conversation in a folder becomes ambiguous as soon as two tasks share a checkout.

## Send another message later

I tested this with an archived conversation after Desktop had stopped running the session. In the same directory, with `id` set to the saved CLI UUID, I ran the equivalent of this.

```bash
printf '%s\n' 'The discount starts at exactly 100. Does that explain the failure?' |
  claude -p --resume "$id" &&
  open -g "claude://resume?session=$id"
```

The CLI appended a turn. Opening the link again brought the archived conversation back with its history and both follow-ups intact.

**One writer at a time.** A quiet Desktop window can still have a live process holding the session. Running a second writer against the same transcript risks divergent history. My wrapper deferred when the folder was busy, returning exit code `75` so a queue could retry. The snippets above assume you've already checked that the session is free.

I tested this on August 16–18, 2026 with Claude Desktop 1.30096.5 and Claude Code CLI 2.1.223. The Desktop import behaviour was undocumented. I'd repeat the two-message test after an upgrade. A custom CLI system prompt didn't carry over into Desktop, either. For an actual webhook I'd verify the sender, keep tool permissions narrow and treat incoming text as untrusted data.
