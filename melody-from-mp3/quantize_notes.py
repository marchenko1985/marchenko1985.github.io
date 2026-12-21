#!/usr/bin/env python3
"""
Step 6 (v2): Quantize Notes to Beat Grid

Snaps note onsets/offsets to nearest 16th note positions,
merges consecutive same-pitch notes, and removes very short notes.

Output: quantized_notes.txt with beat-aligned notes
"""

import json
import argparse
import numpy as np


def load_beat_info(beat_path: str) -> dict:
    """Load beat info from JSON."""
    with open(beat_path, 'r') as f:
        return json.load(f)


def load_notes(notes_path: str) -> list:
    """Load notes from TSV."""
    notes = []
    with open(notes_path, 'r', encoding='utf-8') as f:
        header = f.readline()
        has_vowel = 'vowel' in header
        for line in f:
            parts = line.strip().split('\t')
            if len(parts) >= 7:
                notes.append({
                    'start': float(parts[0]),
                    'end': float(parts[1]),
                    'duration': float(parts[2]),
                    'frequency': float(parts[3]),
                    'midi': float(parts[4]),
                    'note': parts[5],
                    'word': parts[6],
                    'vowel': parts[7] if has_vowel and len(parts) > 7 else ''
                })
    return notes


def snap_to_grid(time: float, grid: list, tolerance: float = None) -> float:
    """
    Snap a time value to the nearest grid position.

    Args:
        time: Time value to snap
        grid: List of grid positions
        tolerance: Maximum snap distance (None = always snap)

    Returns:
        Snapped time value
    """
    grid_array = np.array(grid)
    idx = np.argmin(np.abs(grid_array - time))
    snapped = grid[idx]

    if tolerance is not None:
        if abs(snapped - time) > tolerance:
            return time  # Don't snap if too far

    return snapped


def quantize_notes(notes_path: str, beat_path: str, output_path: str,
                   snap_tolerance_factor: float = 0.5):
    """
    Quantize notes to beat grid.

    Args:
        notes_path: Path to raw_notes_v2.txt
        beat_path: Path to beat_info.json
        output_path: Output file path
        snap_tolerance_factor: Snap if within this fraction of 16th note
    """
    print(f"Loading notes: {notes_path}")
    notes = load_notes(notes_path)
    print(f"  Notes: {len(notes)}")

    print(f"Loading beat info: {beat_path}")
    beat_info = load_beat_info(beat_path)
    grid = beat_info['sixteenth_grid']
    sixteenth_dur = beat_info['sixteenth_note_duration_sec']
    bpm = beat_info['bpm']

    print(f"  BPM: {bpm}")
    print(f"  16th note grid: {len(grid)} points")
    print(f"  16th note duration: {sixteenth_dur:.3f}s")

    snap_tolerance = sixteenth_dur * snap_tolerance_factor
    print(f"  Snap tolerance: {snap_tolerance:.3f}s")

    print("\nQuantizing notes...")
    quantized = []

    for note in notes:
        # Snap start and end to grid
        q_start = snap_to_grid(note['start'], grid, snap_tolerance)
        q_end = snap_to_grid(note['end'], grid, snap_tolerance)

        # Ensure minimum duration
        if q_end <= q_start:
            q_end = q_start + sixteenth_dur

        q_duration = q_end - q_start

        quantized.append({
            'start': q_start,
            'end': q_end,
            'duration': q_duration,
            'frequency': note['frequency'],
            'midi': note['midi'],
            'note': note['note'],
            'word': note['word'],
            'vowel': note['vowel'],
            'original_start': note['start'],
            'original_end': note['end'],
            'start_offset': q_start - note['start'],
            'end_offset': q_end - note['end']
        })

    # Sort by start time
    quantized.sort(key=lambda x: x['start'])

    # Merge consecutive notes with same pitch
    print("Merging consecutive same-pitch notes...")
    merged = []

    for note in quantized:
        if merged:
            prev = merged[-1]
            # Same pitch (within 1 semitone) and continuous?
            same_pitch = abs(note['midi'] - prev['midi']) < 1
            continuous = abs(note['start'] - prev['end']) < sixteenth_dur * 0.5

            if same_pitch and continuous:
                # Merge: extend previous note
                prev['end'] = note['end']
                prev['duration'] = prev['end'] - prev['start']
                # Append word if different
                if note['word'] and note['word'] != prev['word']:
                    prev['word'] = prev['word'] + '/' + note['word'] if prev['word'] else note['word']
                continue

        merged.append(note.copy())

    print(f"  Notes before merge: {len(quantized)}")
    print(f"  Notes after merge: {len(merged)}")

    # Remove very short notes (less than half a 16th note)
    min_keep_duration = sixteenth_dur * 0.5
    filtered = [n for n in merged if n['duration'] >= min_keep_duration]

    removed = len(merged) - len(filtered)
    if removed > 0:
        print(f"  Removed {removed} very short notes")

    # Fix overlapping notes
    for i in range(len(filtered) - 1):
        if filtered[i]['end'] > filtered[i + 1]['start']:
            # Truncate current note
            filtered[i]['end'] = filtered[i + 1]['start']
            filtered[i]['duration'] = filtered[i]['end'] - filtered[i]['start']

    # Write output
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write("start\tend\tduration\tfrequency\tmidi\tnote\tword\tvowel\tstart_offset\tend_offset\n")
        for n in filtered:
            f.write(f"{n['start']:.3f}\t{n['end']:.3f}\t{n['duration']:.3f}\t"
                   f"{n['frequency']:.1f}\t{n['midi']:.1f}\t{n['note']}\t"
                   f"{n['word']}\t{n['vowel']}\t{n.get('start_offset', 0):.3f}\t{n.get('end_offset', 0):.3f}\n")

    # Statistics
    durations = [n['duration'] for n in filtered]
    offsets = [abs(n.get('start_offset', 0)) for n in filtered]

    print(f"\nQuantization statistics:")
    print(f"  Final note count: {len(filtered)}")
    print(f"  Duration range: {min(durations):.3f}s - {max(durations):.3f}s")
    print(f"  Mean duration: {np.mean(durations):.3f}s")
    print(f"  Mean start offset: {np.mean(offsets):.3f}s")
    print(f"  Max start offset: {max(offsets):.3f}s")

    # Notes per bar estimate
    total_duration = filtered[-1]['end'] - filtered[0]['start'] if filtered else 0
    bars = total_duration / (beat_info['beat_duration_sec'] * 4)
    notes_per_bar = len(filtered) / bars if bars > 0 else 0
    print(f"  Estimated notes per bar: {notes_per_bar:.1f}")

    print(f"\n✅ Saved to: {output_path}")

    return filtered


def main():
    parser = argparse.ArgumentParser(description="Quantize notes to beat grid")
    parser.add_argument("-n", "--notes", default="raw_notes_v2.txt",
                        help="Path to raw notes file")
    parser.add_argument("-b", "--beats", default="beat_info.json",
                        help="Path to beat info JSON")
    parser.add_argument("-o", "--output", default="quantized_notes.txt",
                        help="Output file")
    parser.add_argument("-t", "--tolerance", type=float, default=0.5,
                        help="Snap tolerance as fraction of 16th note (default: 0.5)")
    args = parser.parse_args()

    quantize_notes(args.notes, args.beats, args.output, args.tolerance)


if __name__ == "__main__":
    main()
