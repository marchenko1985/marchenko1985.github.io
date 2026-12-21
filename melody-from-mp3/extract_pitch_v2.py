#!/usr/bin/env python3
"""
Step 3 (v2): Pitch Contour Extraction with Smoothing

Extracts continuous pitch (F0) from isolated vocals using CREPE,
then applies median filtering to remove vibrato and short pitch wobbles.

Output: pitch_contour_v2.csv with smoothed frequencies
"""

import sys
import json
import argparse
import crepe
import numpy as np
from scipy.io import wavfile
from scipy.ndimage import median_filter


def hz_to_midi(freq):
    """Convert frequency in Hz to MIDI note number."""
    if freq <= 0:
        return 0
    return 69 + 12 * np.log2(freq / 440.0)


def midi_to_hz(midi):
    """Convert MIDI note number to frequency in Hz."""
    if midi <= 0:
        return 0
    return 440.0 * (2 ** ((midi - 69) / 12))


def extract_pitch_v2(input_audio: str, output_csv: str, beat_info_path: str = None,
                     smoothing_window_ms: float = 50.0, step_size_ms: int = 10):
    """
    Extract pitch contour with smoothing.

    Args:
        input_audio: Path to vocals.wav
        output_csv: Output CSV path
        beat_info_path: Path to beat_info.json (for min duration info)
        smoothing_window_ms: Median filter window in milliseconds
        step_size_ms: CREPE step size in milliseconds
    """
    print(f"Loading audio from {input_audio}...")
    sr, audio = wavfile.read(input_audio)

    # Convert to mono if stereo
    if len(audio.shape) > 1:
        audio = np.mean(audio, axis=1)

    # Convert to float32 and normalize
    audio = audio.astype(np.float32)
    if audio.max() > 1.0:
        audio = audio / 32768.0

    duration = len(audio) / sr
    print(f"Audio duration: {duration:.2f} seconds")

    # Load beat info if provided
    min_note_duration = 0.1  # default
    if beat_info_path:
        try:
            with open(beat_info_path, 'r') as f:
                beat_info = json.load(f)
            min_note_duration = beat_info.get('sixteenth_note_duration_sec', 0.1)
            print(f"Min note duration from BPM: {min_note_duration:.3f}s")
        except:
            pass

    print(f"Running CREPE pitch tracking...")
    time, frequency, confidence, activation = crepe.predict(
        audio,
        sr,
        model_capacity='full',
        viterbi=True,
        step_size=step_size_ms,
        verbose=1
    )

    print(f"Extracted {len(time)} pitch frames")

    # Calculate smoothing window size in frames
    window_frames = int(smoothing_window_ms / step_size_ms)
    if window_frames % 2 == 0:
        window_frames += 1  # median filter needs odd window
    window_frames = max(3, window_frames)  # minimum 3 frames

    print(f"Applying median filter: {smoothing_window_ms}ms window ({window_frames} frames)")

    # Convert to MIDI for smoothing (better for pitch intervals)
    midi_pitch = np.array([hz_to_midi(f) if f > 0 and c > 0.3 else 0
                          for f, c in zip(frequency, confidence)])

    # Create mask for voiced frames
    voiced_mask = (confidence > 0.5) & (frequency > 50)

    # Apply median filter only to voiced sections
    midi_smoothed = midi_pitch.copy()

    # Find contiguous voiced segments and smooth each
    in_voiced = False
    segment_start = 0

    for i in range(len(voiced_mask) + 1):
        is_voiced = voiced_mask[i] if i < len(voiced_mask) else False

        if is_voiced and not in_voiced:
            segment_start = i
            in_voiced = True
        elif not is_voiced and in_voiced:
            segment_end = i
            segment = midi_pitch[segment_start:segment_end]
            if len(segment) >= window_frames:
                midi_smoothed[segment_start:segment_end] = median_filter(segment, size=window_frames)
            in_voiced = False

    # Convert back to Hz
    frequency_smoothed = np.array([midi_to_hz(m) if m > 0 else 0 for m in midi_smoothed])

    # Write to CSV
    print(f"Writing results to {output_csv}...")
    with open(output_csv, 'w') as f:
        f.write("time,frequency,frequency_smoothed,confidence,voiced\n")
        for t, freq, freq_sm, conf in zip(time, frequency, frequency_smoothed, confidence):
            voiced = 1 if conf > 0.5 and freq > 50 else 0
            f.write(f"{t:.3f},{freq:.2f},{freq_sm:.2f},{conf:.4f},{voiced}\n")

    # Statistics
    voiced_freqs = frequency_smoothed[voiced_mask]
    print(f"\nPitch Statistics:")
    print(f"  Total frames: {len(frequency)}")
    print(f"  Voiced frames: {np.sum(voiced_mask)} ({100*np.mean(voiced_mask):.1f}%)")
    if len(voiced_freqs) > 0:
        print(f"  Frequency range: {voiced_freqs.min():.1f} - {voiced_freqs.max():.1f} Hz")
        print(f"  Mean frequency: {np.mean(voiced_freqs):.1f} Hz")

    # Compare smoothing effect
    raw_changes = np.sum(np.abs(np.diff(midi_pitch[voiced_mask])) > 0.5)
    smooth_changes = np.sum(np.abs(np.diff(midi_smoothed[voiced_mask])) > 0.5)
    print(f"\nSmoothing effect:")
    print(f"  Pitch changes (raw): {raw_changes}")
    print(f"  Pitch changes (smoothed): {smooth_changes}")
    print(f"  Reduction: {100*(1 - smooth_changes/max(1,raw_changes)):.1f}%")

    print(f"\n✅ Pitch extraction complete: {output_csv}")

    return time, frequency_smoothed, confidence


def main():
    parser = argparse.ArgumentParser(description="Extract pitch with smoothing")
    parser.add_argument("audio", nargs="?", default="separated/htdemucs/chorus/vocals.wav",
                        help="Path to vocals audio file")
    parser.add_argument("-o", "--output", default="pitch_contour_v2.csv",
                        help="Output CSV file")
    parser.add_argument("-b", "--beats", default="beat_info.json",
                        help="Path to beat_info.json")
    parser.add_argument("-w", "--window", type=float, default=50.0,
                        help="Smoothing window in milliseconds (default: 50)")
    args = parser.parse_args()

    extract_pitch_v2(args.audio, args.output, args.beats, args.window)


if __name__ == "__main__":
    main()
