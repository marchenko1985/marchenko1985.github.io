#!/usr/bin/env python3
"""
Step 1: BPM and Beat Detection
Analyzes no_vocals.wav to detect tempo and beat positions.
Output: beat_info.json with BPM, beat times, and bar boundaries.
"""

import json
import argparse
import numpy as np
import librosa


def detect_bpm_and_beats(audio_path: str, output_path: str = "beat_info.json"):
    """
    Detect BPM and beat positions from audio file.

    Args:
        audio_path: Path to audio file (preferably instrumental/no_vocals)
        output_path: Path to output JSON file
    """
    print(f"Loading audio: {audio_path}")
    y, sr = librosa.load(audio_path, sr=None)
    duration = len(y) / sr
    print(f"  Duration: {duration:.2f}s, Sample rate: {sr} Hz")

    # Detect tempo and beats
    print("Detecting tempo and beats...")
    tempo, beat_frames = librosa.beat.beat_track(y=y, sr=sr)

    # Convert tempo to scalar if needed (librosa >= 0.10 returns array)
    if hasattr(tempo, '__len__'):
        tempo = float(tempo[0]) if len(tempo) > 0 else float(tempo)
    else:
        tempo = float(tempo)

    # Convert beat frames to time
    beat_times = librosa.frames_to_time(beat_frames, sr=sr)

    # Calculate beat duration and bar info (assuming 4/4 time signature)
    beat_duration = 60.0 / tempo
    beats_per_bar = 4
    sixteenth_note_duration = beat_duration / 4

    # Extrapolate beats to cover full audio duration
    # Extend backwards if first beat is late
    if len(beat_times) > 0 and beat_times[0] > beat_duration:
        first_beat = beat_times[0]
        prepend_beats = []
        t = first_beat - beat_duration
        while t >= 0:
            prepend_beats.insert(0, t)
            t -= beat_duration
        beat_times = np.concatenate([prepend_beats, beat_times])

    # Extend forward if last beat is before audio end
    if len(beat_times) > 0:
        last_beat = beat_times[-1]
        while last_beat + beat_duration <= duration:
            last_beat += beat_duration
            beat_times = np.append(beat_times, last_beat)

    # Generate bar boundaries (every 4 beats)
    bar_times = []
    for i in range(0, len(beat_times), beats_per_bar):
        if i < len(beat_times):
            bar_times.append(float(beat_times[i]))

    # Generate 16th note grid
    sixteenth_grid = []
    start_time = beat_times[0] if len(beat_times) > 0 else 0
    end_time = duration
    t = start_time
    while t <= end_time:
        sixteenth_grid.append(round(t, 4))
        t += sixteenth_note_duration

    # Build output
    beat_info = {
        "bpm": round(tempo, 1),
        "time_signature": "4/4",
        "beat_duration_sec": round(beat_duration, 4),
        "sixteenth_note_duration_sec": round(sixteenth_note_duration, 4),
        "total_beats": len(beat_times),
        "total_bars": len(bar_times),
        "beat_times": [round(t, 4) for t in beat_times],
        "bar_times": bar_times,
        "sixteenth_grid": sixteenth_grid,
        "audio_duration_sec": round(duration, 2)
    }

    # Save to JSON
    with open(output_path, 'w') as f:
        json.dump(beat_info, f, indent=2)

    print(f"\nResults:")
    print(f"  BPM: {beat_info['bpm']}")
    print(f"  Beat duration: {beat_info['beat_duration_sec']:.4f}s")
    print(f"  16th note duration: {beat_info['sixteenth_note_duration_sec']:.4f}s (min note duration)")
    print(f"  Total beats: {beat_info['total_beats']}")
    print(f"  Total bars: {beat_info['total_bars']}")
    print(f"  16th note grid points: {len(sixteenth_grid)}")
    print(f"\nSaved to: {output_path}")

    return beat_info


def main():
    parser = argparse.ArgumentParser(description="Detect BPM and beats from audio")
    parser.add_argument("audio", nargs="?", default="separated/htdemucs/chorus/no_vocals.wav",
                        help="Path to audio file (default: separated/htdemucs/chorus/no_vocals.wav)")
    parser.add_argument("-o", "--output", default="beat_info.json",
                        help="Output JSON file (default: beat_info.json)")
    args = parser.parse_args()

    detect_bpm_and_beats(args.audio, args.output)


if __name__ == "__main__":
    main()
