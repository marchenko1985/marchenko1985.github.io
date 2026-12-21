# Local text-to-speech on a Mac for narration and dialogue

For a quick draft I'd still start with Kokoro 82M. In the October trial, `af_heart` and `af_sarah` produced clean narration at roughly ten times real time. I switched models when I needed the same narrator to sound excited in one section and calm in the next.

## Keeping one narrator across takes

The best result in October came from Qwen3-TTS 1.7B via `mlx-audio` on MLX. I used VoiceDesign to invent a narrator from a description, picked one take and cut it into short clips by mood. Then I used the Base model with the matching clip for each new section. That let me change the script without asking VoiceDesign to invent the speaker again.

The original takes and reference clips were discarded. To repeat this with a new voice, keep the chosen clips until the last script revision.

## Where to split dialogue

In November I tried expressive dialogue in English and Russian on an M5 MacBook with 32 GB of memory. Fish Audio Drama 3 ran at about real time once warm. To my ear it followed cues like `[whispers]` more convincingly than Fish S2 Pro or Higgs v3. A lively reference helped. Without a reference the voice could change between requests.

Whole scenes sometimes lost sentences or jumped in volume. Rendering one line at a time made a failed take cheap to replace. A cue could affect the rest of its line, so even a single sentence in a book might need three renders.

```text
Alex      | [whispers] Is that the last train?
Narrator  | Alex checked the clock.
Alex      | We can still make it.
```

Use the same reference for both Alex lines. Insert pauses when joining the clips. Apply one gain adjustment per speaker across the scene. Normalizing every line independently made the whisper as loud as ordinary speech.

An eight-minute scene worked this way. For another model trial I'd start with the three lines above and listen for voice consistency, a quieter first line and a return to normal delivery on the third.
