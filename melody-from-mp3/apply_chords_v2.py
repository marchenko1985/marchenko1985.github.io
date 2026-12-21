#!/usr/bin/env python3
"""
Step 7 (v2): Apply Chord Filtering

Applies chord constraints using beat-aligned chord timing.
Corrects notes that are too far from chord tones.

Output: filtered_notes_v2.txt with chord-corrected notes
"""

import argparse
import numpy as np


# Note names
NOTE_NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']

# Root note to pitch class mapping
ROOT_MAP = {
    'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3,
    'E': 4, 'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8,
    'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11
}


def get_chord_pitches(chord_symbol: str) -> list:
    """Get pitch classes (0-11) for a chord symbol."""
    # Extract root note
    root = None
    root_str = None
    for note_str, pc in ROOT_MAP.items():
        if chord_symbol.startswith(note_str):
            root = pc
            root_str = note_str
            break

    if root is None:
        return []

    # Determine chord quality from suffix
    suffix = chord_symbol[len(root_str):].lower()

    if suffix in ['m', 'min', 'minor']:
        # Minor chord
        return [root, (root + 3) % 12, (root + 7) % 12]
    elif suffix in ['', 'maj', 'major']:
        # Major chord
        return [root, (root + 4) % 12, (root + 7) % 12]
    elif suffix in ['dim', 'diminished']:
        return [root, (root + 3) % 12, (root + 6) % 12]
    elif suffix in ['aug', 'augmented']:
        return [root, (root + 4) % 12, (root + 8) % 12]
    elif suffix.startswith('7'):
        return [root, (root + 4) % 12, (root + 7) % 12, (root + 10) % 12]
    elif suffix.startswith('m7'):
        return [root, (root + 3) % 12, (root + 7) % 12, (root + 10) % 12]
    else:
        return [root, (root + 4) % 12, (root + 7) % 12]


def load_chord_timing(chord_path: str) -> list:
    """Load chord timing from TSV."""
    chords = []
    with open(chord_path, 'r') as f:
        header = f.readline()
        for line in f:
            parts = line.strip().split('\t')
            if len(parts) >= 3:
                chords.append({
                    'start': float(parts[0]),
                    'end': float(parts[1]),
                    'chord': parts[2]
                })
    return chords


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


def get_chord_at_time(chords: list, time: float) -> dict:
    """Get chord active at given time."""
    for chord in chords:
        if chord['start'] <= time < chord['end']:
            return chord
    # Return last chord if past end
    if chords and time >= chords[-1]['end']:
        return chords[-1]
    return None


def midi_to_pitch_class(midi: float) -> int:
    """Convert MIDI note to pitch class (0-11)."""
    return int(round(midi)) % 12


def pitch_class_to_note(pc: int, octave: int) -> str:
    """Convert pitch class and octave to note name."""
    return f"{NOTE_NAMES[pc]}{octave}"


def distance_to_chord(midi: float, chord_pitches: list) -> int:
    """Get minimum semitone distance from note to chord tones."""
    pc = midi_to_pitch_class(midi)
    min_dist = 12
    for chord_pc in chord_pitches:
        dist = min(abs(pc - chord_pc), 12 - abs(pc - chord_pc))
        min_dist = min(min_dist, dist)
    return min_dist


def snap_to_chord(midi: float, chord_pitches: list) -> float:
    """Snap MIDI note to nearest chord tone, preserving octave."""
    pc = midi_to_pitch_class(midi)
    octave = int(round(midi)) // 12

    # Find nearest chord tone
    min_dist = 12
    nearest_pc = pc
    for chord_pc in chord_pitches:
        # Check both directions
        dist_up = (chord_pc - pc) % 12
        dist_down = (pc - chord_pc) % 12
        dist = min(dist_up, dist_down)

        if dist < min_dist:
            min_dist = dist
            nearest_pc = chord_pc

    # Return MIDI with same octave but snapped pitch class
    return octave * 12 + nearest_pc


def apply_chords_v2(notes_path: str, chords_path: str, output_path: str,
                    snap_threshold: int = 2, flag_threshold: int = 4):
    """
    Apply chord filtering to notes.

    Args:
        notes_path: Path to quantized_notes.txt
        chords_path: Path to chord_timing_v2.txt
        output_path: Output file path
        snap_threshold: Snap notes within this many semitones to chord
        flag_threshold: Flag notes beyond this many semitones as outliers
    """
    print(f"Loading notes: {notes_path}")
    notes = load_notes(notes_path)
    print(f"  Notes: {len(notes)}")

    print(f"Loading chords: {chords_path}")
    chords = load_chord_timing(chords_path)
    print(f"  Chords: {len(chords)}")

    # Get unique chords
    unique_chords = set(c['chord'] for c in chords)
    print(f"  Unique chords: {unique_chords}")

    print("\nApplying chord filtering...")
    filtered = []
    stats = {'no_change': 0, 'snapped': 0, 'flagged': 0}

    for note in notes:
        # Get chord at note midpoint
        mid_time = (note['start'] + note['end']) / 2
        chord = get_chord_at_time(chords, mid_time)

        if chord is None:
            # No chord - keep as is
            note['chord'] = 'N/C'
            note['correction'] = 'none'
            filtered.append(note)
            stats['no_change'] += 1
            continue

        chord_symbol = chord['chord']
        chord_pitches = get_chord_pitches(chord_symbol)

        if not chord_pitches:
            note['chord'] = chord_symbol
            note['correction'] = 'none'
            filtered.append(note)
            stats['no_change'] += 1
            continue

        # Calculate distance to chord
        distance = distance_to_chord(note['midi'], chord_pitches)

        note['chord'] = chord_symbol
        note['original_note'] = note['note']
        note['original_midi'] = note['midi']

        if distance <= 1:
            # Within chord or one semitone - no change
            note['correction'] = 'none'
            stats['no_change'] += 1
        elif distance <= snap_threshold:
            # Close enough - snap to nearest chord tone
            new_midi = snap_to_chord(note['midi'], chord_pitches)
            new_pc = midi_to_pitch_class(new_midi)
            new_octave = (int(new_midi) // 12) - 1  # Convert MIDI octave to musical octave
            note['midi'] = new_midi
            note['note'] = pitch_class_to_note(new_pc, new_octave)
            note['frequency'] = 440 * (2 ** ((new_midi - 69) / 12))
            note['correction'] = f'snapped_{distance}st'
            stats['snapped'] += 1
        elif distance <= flag_threshold:
            # Somewhat far - snap but flag
            new_midi = snap_to_chord(note['midi'], chord_pitches)
            new_pc = midi_to_pitch_class(new_midi)
            new_octave = (int(new_midi) // 12) - 1  # -1 for MIDI-to-musical octave
            note['midi'] = new_midi
            note['note'] = pitch_class_to_note(new_pc, new_octave)
            note['frequency'] = 440 * (2 ** ((new_midi - 69) / 12))
            note['correction'] = f'snapped_{distance}st'
            stats['snapped'] += 1
        else:
            # Too far - flag as outlier but keep original
            note['correction'] = f'outlier_{distance}st'
            stats['flagged'] += 1

        filtered.append(note)

    # Write output
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write("start\tend\tduration\tfrequency\tmidi\tnote\tword\tchord\tcorrection\n")
        for n in filtered:
            f.write(f"{n['start']:.3f}\t{n['end']:.3f}\t{n['duration']:.3f}\t"
                   f"{n['frequency']:.1f}\t{n['midi']:.1f}\t{n['note']}\t"
                   f"{n['word']}\t{n['chord']}\t{n['correction']}\n")

    # Statistics
    total = len(filtered)
    print(f"\nCorrection statistics:")
    print(f"  No change: {stats['no_change']} ({100*stats['no_change']/total:.1f}%)")
    print(f"  Snapped: {stats['snapped']} ({100*stats['snapped']/total:.1f}%)")
    print(f"  Outliers: {stats['flagged']} ({100*stats['flagged']/total:.1f}%)")

    # Note distribution after filtering
    print(f"\nNote distribution after filtering:")
    note_counts = {}
    for n in filtered:
        note_counts[n['note']] = note_counts.get(n['note'], 0) + 1
    for note, count in sorted(note_counts.items(), key=lambda x: -x[1])[:10]:
        print(f"  {note}: {count}")

    print(f"\n✅ Saved to: {output_path}")

    return filtered


def main():
    parser = argparse.ArgumentParser(description="Apply chord filtering to notes")
    parser.add_argument("-n", "--notes", default="quantized_notes.txt",
                        help="Path to quantized notes file")
    parser.add_argument("-c", "--chords", default="chord_timing_v2.txt",
                        help="Path to chord timing file")
    parser.add_argument("-o", "--output", default="filtered_notes_v2.txt",
                        help="Output file")
    parser.add_argument("--snap", type=int, default=2,
                        help="Snap threshold in semitones (default: 2)")
    parser.add_argument("--flag", type=int, default=4,
                        help="Flag threshold in semitones (default: 4)")
    args = parser.parse_args()

    apply_chords_v2(args.notes, args.chords, args.output, args.snap, args.flag)


if __name__ == "__main__":
    main()
