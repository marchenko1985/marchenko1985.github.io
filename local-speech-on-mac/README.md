# Local text-to-speech on a Mac for narration and dialogue

For a quick draft I'd still start with Kokoro 82M. In the October trial, `af_heart` and `af_sarah` produced clean narration at roughly ten times real time. I switched models when I needed the same narrator to sound excited in one section and calm in the next.

## Keeping one narrator across takes

The best result in October came from Qwen3-TTS 1.7B via `mlx-audio` on MLX. I used VoiceDesign to invent a narrator from a description, picked one take and cut it into short clips by mood. Then I used the Base model with the matching clip for each new section. That let me change the script without asking VoiceDesign to invent the speaker again.

The original takes and reference clips were discarded. To repeat this with a new voice, keep the chosen clips until the last script revision.

### Reusing a take with Qwen

Each mood needed a pair of files. `calm.wav` contains the selected synthetic narrator and `calm.txt` is the exact transcript of that clip. The new sentence goes in `text`. Mixing up the reference transcript and the new script changes the conditioning.

This is the core of the October script, reduced to one section. I used Python 3.12, `mlx-audio` 0.6.0 and MLX 0.32.4. The public cloning path in that version imposed a minimum repetition penalty of 1.5. The preferred take used 1.1, which is why the script called a private method. Check that method's signature before reusing the code on another version.

```python
from pathlib import Path
import numpy as np
import soundfile as sf
from mlx_audio.tts.utils import load_model
from mlx_audio.utils import load_audio

model = load_model("mlx-community/Qwen3-TTS-12Hz-1.7B-Base-bf16")
parts = []
for result in model._generate_icl(
    text="The first train leaves at sunrise.",
    ref_audio=load_audio("calm.wav", sample_rate=model.sample_rate),
    ref_text=Path("calm.txt").read_text(),
    language="english", temperature=1.1, repetition_penalty=1.1,
):
    parts.append(np.asarray(result.audio, dtype=np.float32).reshape(-1))
    rate = result.sample_rate

if not parts:
    raise RuntimeError("No audio returned")
sf.write("line.wav", np.concatenate(parts), rate)
```

I kept the model loaded between sections and inserted 0.45 seconds of silence at the output sample rate between them.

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

### Which lines to render again

In the November script I transcribed each take, stripped performance cues from the expected words and checked for missing words and gaps. This reduced version returns both the retry decision and the score used to choose between attempts.

```python
def evaluate_take(expected, heard, longest_silence):
    matched = sum(word in heard for word in expected)
    coverage = matched / len(expected) if expected else 1.0
    long_gap = longest_silence > 2.0
    return coverage >= 0.85 and not long_gap, coverage - int(long_gap)
```

Stop at the first passing take. Otherwise keep the higher score after two tries and flag it for listening. This is a cheap omission check. It misses changes in word order and repeated words. A sound-only cue has no words to compare.

### Preserving a whisper

Measure RMS on speech frames only. The script used 50 ms frames and excluded frames more than about 40 dB below the loudest frame in that line. For each speaker, collect the resulting line levels in dBFS, then apply the same gain to each line before joining.

```python
from statistics import median

def level_line(samples, speaker_levels, extra_db=0):
    gain_db = -20.0 - median(speaker_levels) + extra_db
    scale = 10 ** (gain_db / 20)
    peak = max(map(abs, samples), default=0) * scale
    if peak > 0.95:
        scale *= 0.95 / peak
    return [x * scale for x in samples]
```

For levels of −34, −23 and −22 dBFS, the median is −23. Each line gains 3 dB unless the peak limit intervenes. The whisper stays 11 dB below the middle line. Insert 0.35 seconds between lines from one speaker and 0.5 seconds when the speaker changes. The original script logged start and end times per line so a suspect take could be found in the finished scene.
