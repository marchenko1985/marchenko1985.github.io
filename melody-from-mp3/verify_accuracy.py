#!/usr/bin/env python3
"""
Verification: Compare raw pitch contour with final melody notes.

This script checks how accurately our melody extraction matches the original
pitch measurements from CREPE.

Usage:
    python verify_accuracy.py pitch_contour.csv melody_notes.txt
"""

import sys
import csv
import numpy as np

def hz_to_cents(freq1, freq2):
    """Calculate the difference in cents between two frequencies."""
    if freq1 <= 0 or freq2 <= 0:
        return None
    return 1200 * np.log2(freq2 / freq1)

def note_to_hz(note_name):
    """Convert note name (e.g., F#4) to frequency in Hz."""
    note_map = {'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5,
                'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11}

    # Parse note name
    if '#' in note_name:
        note = note_name[:2]
        octave = int(note_name[2:])
    else:
        note = note_name[0]
        octave = int(note_name[1:])

    # Calculate MIDI note number
    midi = (octave + 1) * 12 + note_map[note]

    # Convert to Hz (A4 = 440 Hz = MIDI 69)
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))

def load_pitch_contour(csv_file):
    """Load pitch contour from CREPE output."""
    times = []
    frequencies = []
    confidences = []

    with open(csv_file, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            times.append(float(row['time']))
            frequencies.append(float(row['frequency']))
            confidences.append(float(row['confidence']))

    return np.array(times), np.array(frequencies), np.array(confidences)

def load_melody_notes(txt_file):
    """Load final melody notes. Supports both old and new formats."""
    notes = []

    with open(txt_file, 'r') as f:
        lines = f.readlines()
        for line in lines:
            line = line.strip()
            # Skip empty lines, comments, and headers
            if not line or line.startswith('#') or line.startswith('time') or line.startswith('start'):
                continue
            parts = line.split('\t')

            # New format: start end duration frequency midi note word chord correction
            if len(parts) >= 8:
                notes.append({
                    'time': float(parts[0]),
                    'note': parts[5],
                    'duration': float(parts[2]),
                    'chord': parts[7],
                    'lyric': parts[6]  # word
                })
            # Old format: time note duration chord lyric
            elif len(parts) >= 5:
                time_str = parts[0].rstrip('s')
                duration_str = parts[2].rstrip('s')
                notes.append({
                    'time': float(time_str),
                    'note': parts[1],
                    'duration': float(duration_str),
                    'chord': parts[3],
                    'lyric': parts[4]
                })

    return notes

def verify_note(note, times, frequencies, confidences, confidence_threshold=0.5):
    """Verify a single note against pitch contour."""
    note_start = note['time']
    note_end = note['time'] + note['duration']
    note_freq = note_to_hz(note['note'])

    # Find pitch frames within this note's time range
    mask = (times >= note_start) & (times <= note_end) & (confidences >= confidence_threshold)
    segment_freqs = frequencies[mask]
    segment_confs = confidences[mask]

    if len(segment_freqs) == 0:
        return None  # No confident pitch data

    # Calculate median frequency from raw measurements
    median_freq = np.median(segment_freqs)

    # Calculate cents difference
    cents_diff = hz_to_cents(note_freq, median_freq)

    return {
        'note_freq': note_freq,
        'measured_freq': median_freq,
        'cents_diff': cents_diff,
        'num_frames': len(segment_freqs),
        'mean_confidence': np.mean(segment_confs)
    }

def main(pitch_csv, melody_txt):
    print("=" * 70)
    print("Melody Extraction Accuracy Verification")
    print("=" * 70)

    print(f"\nLoading pitch contour from {pitch_csv}...")
    times, frequencies, confidences = load_pitch_contour(pitch_csv)
    print(f"  Loaded {len(times)} pitch frames")

    print(f"\nLoading melody notes from {melody_txt}...")
    notes = load_melody_notes(melody_txt)
    print(f"  Loaded {len(notes)} notes")

    print(f"\nVerifying each note against raw pitch measurements...")
    print("=" * 70)

    results = []

    for i, note in enumerate(notes, 1):
        verification = verify_note(note, times, frequencies, confidences)

        if verification is None:
            print(f"{i:2d}. {note['time']:6.2f}s  {note['note']:4s}  ({note['lyric'][:15]:15s})  [No confident pitch data]")
            continue

        results.append(verification)

        cents = verification['cents_diff']
        status = "✓" if abs(cents) < 50 else "⚠" if abs(cents) < 100 else "✗"

        print(f"{i:2d}. {note['time']:6.2f}s  {note['note']:4s}  ({note['lyric'][:15]:15s})  "
              f"{status}  {cents:+6.1f} cents  "
              f"(Expected: {verification['note_freq']:.1f} Hz, Measured: {verification['measured_freq']:.1f} Hz)")

    if not results:
        print("\n⚠️  No notes could be verified!")
        return

    # Calculate statistics
    cents_diffs = [r['cents_diff'] for r in results]

    print("\n" + "=" * 70)
    print("Accuracy Statistics")
    print("=" * 70)

    print(f"\nTotal notes verified: {len(results)} / {len(notes)}")

    print(f"\nCents difference (0 cents = perfect match):")
    print(f"  Mean:   {np.mean(np.abs(cents_diffs)):6.1f} cents")
    print(f"  Median: {np.median(np.abs(cents_diffs)):6.1f} cents")
    print(f"  Std:    {np.std(cents_diffs):6.1f} cents")
    print(f"  Range:  {np.min(cents_diffs):+6.1f} to {np.max(cents_diffs):+6.1f} cents")

    # Categorize accuracy
    excellent = sum(1 for c in cents_diffs if abs(c) < 25)  # < quarter tone
    good = sum(1 for c in cents_diffs if 25 <= abs(c) < 50)  # quarter to half semitone
    acceptable = sum(1 for c in cents_diffs if 50 <= abs(c) < 100)  # half to full semitone
    poor = sum(1 for c in cents_diffs if abs(c) >= 100)  # > 1 semitone

    total = len(cents_diffs)

    print(f"\nAccuracy breakdown:")
    print(f"  Excellent (< 25 cents):   {excellent:3d} ({excellent/total*100:5.1f}%)  ✓✓✓")
    print(f"  Good (25-50 cents):       {good:3d} ({good/total*100:5.1f}%)  ✓✓")
    print(f"  Acceptable (50-100 cents):{acceptable:3d} ({acceptable/total*100:5.1f}%)  ✓")
    print(f"  Poor (> 100 cents):       {poor:3d} ({poor/total*100:5.1f}%)  ✗")

    # Overall grade
    if np.median(np.abs(cents_diffs)) < 25:
        grade = "A+ (Excellent)"
    elif np.median(np.abs(cents_diffs)) < 50:
        grade = "A (Very Good)"
    elif np.median(np.abs(cents_diffs)) < 75:
        grade = "B (Good)"
    elif np.median(np.abs(cents_diffs)) < 100:
        grade = "C (Acceptable)"
    else:
        grade = "D (Needs Improvement)"

    print(f"\n🎵 Overall Grade: {grade}")

    print("\n" + "=" * 70)
    print("Reference:")
    print("  25 cents  = Quarter tone (very noticeable)")
    print("  50 cents  = Half semitone / Quarter step")
    print("  100 cents = Full semitone (e.g., C to C#)")
    print("  200 cents = Whole tone (e.g., C to D)")
    print("=" * 70)

if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python verify_accuracy.py <pitch_contour.csv> <melody_notes.txt>")
        print("Example: python verify_accuracy.py pitch_contour.csv melody_notes.txt")
        sys.exit(1)

    main(sys.argv[1], sys.argv[2])
