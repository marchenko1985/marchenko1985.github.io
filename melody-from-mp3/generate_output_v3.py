#!/usr/bin/env python3
"""
Step 8 (v3): Generate Final Output

Produces melody_notes_v3.txt with clean, readable format.
"""

import argparse
import json
import numpy as np


def load_notes(notes_path: str) -> list:
    """Load notes from TSV."""
    notes = []
    with open(notes_path, 'r', encoding='utf-8') as f:
        header = f.readline()
        for line in f:
            parts = line.strip().split('\t')
            if len(parts) >= 9:
                notes.append({
                    'start': float(parts[0]),
                    'end': float(parts[1]),
                    'duration': float(parts[2]),
                    'frequency': float(parts[3]),
                    'midi': float(parts[4]),
                    'note': parts[5],
                    'word': parts[6],
                    'chord': parts[7],
                    'correction': parts[8]
                })
    return notes


def load_beat_info(beat_path: str) -> dict:
    """Load beat info from JSON."""
    with open(beat_path, 'r') as f:
        return json.load(f)


def generate_output_v3(notes_path: str, beat_path: str, output_path: str):
    """Generate final melody output."""
    print(f"Loading notes: {notes_path}")
    notes = load_notes(notes_path)
    print(f"  Notes: {len(notes)}")

    print(f"Loading beat info: {beat_path}")
    beat_info = load_beat_info(beat_path)
    bpm = beat_info['bpm']

    # Write output
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write(f"# Melody Notes v3 (Conservative)\n")
        f.write(f"# BPM: {bpm}\n")
        f.write(f"# Notes: {len(notes)}\n")
        f.write(f"# Format: time note duration chord lyric\n")
        f.write("#\n")
        f.write("time\tnote\tduration\tchord\tlyric\n")

        for n in notes:
            time_str = f"{n['start']:.2f}s"
            dur_str = f"{n['duration']:.2f}s"
            f.write(f"{time_str}\t{n['note']}\t{dur_str}\t{n['chord']}\t{n['word']}\n")

    # Statistics
    durations = [n['duration'] for n in notes]
    unique_notes = set(n['note'] for n in notes)

    print(f"\n{'='*50}")
    print(f"MELODY NOTES V3 - SUMMARY")
    print(f"{'='*50}")
    print(f"BPM: {bpm}")
    print(f"Total notes: {len(notes)}")
    print(f"Unique pitches: {len(unique_notes)}")

    # Notes per word
    words = set(n['word'] for n in notes)
    print(f"Words covered: {len(words)}")
    print(f"Notes per word: {len(notes)/len(words):.2f}")

    print(f"\nDuration stats:")
    print(f"  Min: {min(durations):.3f}s")
    print(f"  Max: {max(durations):.3f}s")
    print(f"  Mean: {np.mean(durations):.3f}s")

    # Notes per bar
    total_dur = notes[-1]['end'] - notes[0]['start']
    bar_dur = beat_info['beat_duration_sec'] * 4
    bars = total_dur / bar_dur
    print(f"\nMusical structure:")
    print(f"  Bars: ~{bars:.1f}")
    print(f"  Notes/bar: {len(notes)/bars:.1f}")

    print(f"\n✅ Saved to: {output_path}")


def main():
    parser = argparse.ArgumentParser(description="Generate final melody output v3")
    parser.add_argument("-n", "--notes", default="filtered_notes_v3.txt",
                        help="Path to filtered notes file")
    parser.add_argument("-b", "--beats", default="beat_info.json",
                        help="Path to beat info JSON")
    parser.add_argument("-o", "--output", default="melody_notes_v3.txt",
                        help="Output file")
    args = parser.parse_args()

    generate_output_v3(args.notes, args.beats, args.output)


if __name__ == "__main__":
    main()
