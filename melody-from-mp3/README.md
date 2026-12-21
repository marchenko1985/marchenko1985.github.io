# Extracting a vocal melody from an MP3, one word at a time

I wanted a list of notes I could play back, with a start time and duration for each one. A pitch tracker gave me 3,501 measurements for a 35-second chorus. The hard part was deciding how many notes the singer meant to sing.

I tried three ways of cutting up the same phrase. Starting with words gave me 35 notes. Using syllables and allowing smaller pitch changes gave me 68. Going back to words but allowing a singer to hold several pitches on one word gave me 46. I kept the last version because it makes the decisions easy to inspect.

This is a **guided transcription**. I supplied the sung words and a chord chart. The pipeline estimates the vocal pitch and the beat. It doesn't infer the lyrics or the chords from the recording.

## Keep the voice and the backing track

I cut out the chorus first so that every timestamp, including the chord changes, could use the beginning of the clip as zero.

```sh
ffmpeg -ss 70 -to 105 -i song.mp3 -vn -ac 1 -ar 44100 chorus.wav
demucs --two-stems=vocals chorus.wav -o separated
python detect_bpm.py
python extract_pitch_v2.py
```

[detect_bpm.py](detect_bpm.py) uses librosa on `separated/htdemucs/chorus/no_vocals.wav`. The accompaniment gives the beat tracker a steady pulse even when the singer holds a note. The estimate was 110 BPM. In 4/4 a sixteenth note lasts about `60 / 110 / 4 = 0.136` seconds. The script saves the beat positions and subdivisions in `beat_info.json`. The first detected beat can be well after zero.

[extract_pitch_v2.py](extract_pitch_v2.py) runs CREPE on the matching `vocals.wav` with Viterbi decoding and a 10 ms step. It uses NumPy and SciPy to smooth the pitch over 50 ms within voiced runs. It keeps the raw and smoothed frequencies in `pitch_contour_v2.csv`. Keep both if you want to check how much later corrections move the notes.

## Give the pitch tracker word boundaries

I put just the sung words in UTF-8 text, including repetitions in the order performed. The chord symbols stayed out of this file. Montreal Forced Aligner (MFA) needs matching base names for the recording and transcript. I used the Russian models for this clip. Use models matching the language being sung.

```sh
mkdir -p alignment_input
cp separated/htdemucs/chorus/vocals.wav alignment_input/chorus.wav
cp lyrics.txt alignment_input/chorus.txt
mfa model download acoustic russian_mfa
mfa model download dictionary russian_mfa
mfa align alignment_input russian_mfa russian_mfa alignment_output
```

The file to inspect is `alignment_output/chorus.TextGrid`. The parser expects the long TextGrid format with an interval tier named `words`. If it finds zero words, check the tier name and format before tuning any pitch thresholds.

## How many notes fit in a word?

[segment_notes_v3.py](segment_notes_v3.py) looks inside each word for frames above 50 Hz with confidence greater than 0.5. Working in semitones makes a pitch change comparable in different registers.

```python
midi = 69 + 12 * np.log2(frequency_hz / 440)
minimum = beat_info["sixteenth_note_duration_sec"]
max_notes = min(3, max(1, int(word_duration / minimum)))
```

A 200 ms word at this tempo gets one note. A long word can get up to three. A movement of more than three semitones from the running median is a candidate split. The script checks the length of the surrounding segments and keeps the longest ones if there are too many. That cap can throw away a real vocal run. It's a useful parameter to relax if the playback sounds too simple.

[quantize_notes.py](quantize_notes.py) then snaps boundaries to the sixteenth-note grid with a tolerance of half a subdivision. This step explained a discrepancy when I replayed the experiment. The first note started at 0.680 seconds in the pitch analysis and at 0.612 seconds in the saved transcription.

## Rebuild the note list

I used a tab-separated `chord_timing_v2.txt` with times in seconds relative to the clip. Here's a synthetic example. Replace it with the actual chord changes aligned to the backing track.

```text
start	end	chord
0.000	2.182	Am
2.182	4.364	F
```

[apply_chords_v2.py](apply_chords_v2.py) compares each note with nearby chord tones. Keep the uncorrected version. A passing note can be intentional, and snapping it to the harmony changes the melody. [generate_output_v3.py](generate_output_v3.py) writes time, note, duration, chord and lyric. Several scripts default to earlier experiments, so the filenames matter.

```sh
python segment_notes_v3.py
python quantize_notes.py -n raw_notes_v3.txt -o quantized_notes_v3.txt
python apply_chords_v2.py -n quantized_notes_v3.txt -c chord_timing_v2.txt -o filtered_notes_v3.txt
python generate_output_v3.py -n filtered_notes_v3.txt -o melody_notes_v3.txt
python verify_accuracy.py pitch_contour_v2.csv melody_notes_v3.txt
```

I reran these steps from the saved intermediate files. The raw, quantized, chord-adjusted and final v3 files all matched the archived outputs byte for byte. I didn't rerun source separation, alignment or pitch detection. The scripts are snapshots of the experiment. The recording, lyrics and song-specific data aren't included.

## What did the accuracy number measure?

[verify_accuracy.py](verify_accuracy.py) takes the median raw frequency among confident frames inside each output note. It compares that with the frequency of the named note. A semitone is 100 cents.

| Version | Notes with usable frames | Within 50 cents | Median absolute error |
| --- | ---: | ---: | ---: |
| Syllable-based v2 | 66 of 68 | 49 of 66 (74%) | 31.0 cents |
| Word-based v3 | 46 of 46 | 33 of 46 (72%) | 23.1 cents |

The 74% in my original notes was agreement with the same pitch tracker that supplied the input. A missed note never gets scored. A sustained note split into three identical pitches could score perfectly. Even the smaller median error in v3 tells me little about rhythm.

If I tried this again, I'd play the quantized notes against the backing track before applying chord corrections. Then I'd listen to the corrected version at the same tempo. That would help me tell a bad word boundary from a bad pitch estimate or an overenthusiastic correction.
