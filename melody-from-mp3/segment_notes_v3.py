#!/usr/bin/env python3
"""
Step 5 (v3): Conservative Note Segmentation

Uses WORD boundaries (like v1) but allows splitting only when there's
clear, sustained pitch movement. Limits notes per word based on duration.

Key differences from v2:
- Start with word boundaries, not syllables
- Only split on sustained (>200ms) pitch changes of >3 semitones
- Max notes per word = min(3, word_duration / min_note_duration)
- Strictly enforce minimum note duration

Output: raw_notes_v3.txt
"""

import json
import re
import argparse
import numpy as np


NOTE_NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']


def hz_to_midi(freq: float) -> float:
    """Convert frequency in Hz to MIDI note number."""
    if freq <= 0:
        return 0
    return 69 + 12 * np.log2(freq / 440.0)


def midi_to_note_name(midi: float) -> str:
    """Convert MIDI note number to note name with octave."""
    if midi <= 0:
        return "REST"
    midi_int = int(round(midi))
    octave = (midi_int // 12) - 1
    note_idx = midi_int % 12
    return f"{NOTE_NAMES[note_idx]}{octave}"


def load_pitch_contour(pitch_path: str) -> tuple:
    """Load pitch contour from CSV."""
    times = []
    frequencies = []
    confidences = []

    with open(pitch_path, 'r') as f:
        header = f.readline()
        has_smoothed = 'frequency_smoothed' in header

        for line in f:
            parts = line.strip().split(',')
            times.append(float(parts[0]))
            if has_smoothed:
                frequencies.append(float(parts[2]))  # frequency_smoothed
                confidences.append(float(parts[3]))
            else:
                frequencies.append(float(parts[1]))
                confidences.append(float(parts[2]))

    return np.array(times), np.array(frequencies), np.array(confidences)


def parse_textgrid_words(textgrid_path: str) -> list:
    """Parse TextGrid to get word boundaries only."""
    words = []

    with open(textgrid_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Find words tier
    tier_pattern = r'item \[\d+\]:\s+class = "IntervalTier"\s+name = "words".*?intervals: size = \d+(.*?)(?=item \[\d+\]:|$)'
    match = re.search(tier_pattern, content, re.DOTALL)

    if match:
        intervals_text = match.group(1)
        interval_pattern = r'intervals \[\d+\]:\s+xmin = ([\d.]+)\s+xmax = ([\d.]+)\s+text = "([^"]*)"'
        intervals = re.findall(interval_pattern, intervals_text)

        for xmin, xmax, text in intervals:
            if text.strip():  # Skip empty intervals
                words.append({
                    'start': float(xmin),
                    'end': float(xmax),
                    'word': text.strip()
                })

    return words


def load_beat_info(beat_path: str) -> dict:
    """Load beat info from JSON."""
    with open(beat_path, 'r') as f:
        return json.load(f)


def get_pitch_segments(times: np.ndarray, freqs: np.ndarray, confs: np.ndarray,
                       start: float, end: float, min_segment_duration: float = 0.2,
                       semitone_threshold: float = 3.0) -> list:
    """
    Find distinct pitch segments within a time range.
    Only creates a new segment if pitch change is sustained.

    Returns list of (start_time, end_time, median_freq) tuples
    """
    mask = (times >= start) & (times <= end)
    seg_times = times[mask]
    seg_freqs = freqs[mask]
    seg_confs = confs[mask]

    if len(seg_times) == 0:
        return []

    # Filter by confidence
    voiced_mask = (seg_confs > 0.5) & (seg_freqs > 50)

    if np.sum(voiced_mask) < 3:
        # Too few voiced frames - return single segment with median
        voiced_freqs = seg_freqs[voiced_mask]
        if len(voiced_freqs) > 0:
            return [(start, end, np.median(voiced_freqs))]
        return []

    # Convert to MIDI for comparison
    midi_pitches = np.zeros(len(seg_freqs))
    midi_pitches[voiced_mask] = np.array([hz_to_midi(f) for f in seg_freqs[voiced_mask]])

    # Find sustained pitch regions using a sliding window
    window_frames = int(min_segment_duration / 0.01)  # 10ms per frame
    if window_frames < 5:
        window_frames = 5

    segments = []
    current_start_idx = 0
    current_pitches = []

    for i in range(len(seg_times)):
        if not voiced_mask[i]:
            continue

        pitch = midi_pitches[i]

        if not current_pitches:
            current_start_idx = i
            current_pitches = [pitch]
        else:
            # Check if this pitch is significantly different from current segment
            current_median = np.median(current_pitches)
            diff = abs(pitch - current_median)

            if diff > semitone_threshold:
                # Check if we have enough frames for current segment
                if len(current_pitches) >= window_frames // 2:
                    seg_start = seg_times[current_start_idx]
                    seg_end = seg_times[i - 1] if i > 0 else seg_times[i]
                    seg_freq = 440 * (2 ** ((np.median(current_pitches) - 69) / 12))

                    # Only add if duration is sufficient
                    if seg_end - seg_start >= min_segment_duration * 0.5:
                        segments.append((seg_start, seg_end, seg_freq))

                # Start new segment
                current_start_idx = i
                current_pitches = [pitch]
            else:
                current_pitches.append(pitch)

    # Add final segment
    if current_pitches and len(current_pitches) >= window_frames // 3:
        seg_start = seg_times[current_start_idx]
        seg_end = seg_times[-1]
        seg_freq = 440 * (2 ** ((np.median(current_pitches) - 69) / 12))
        if seg_end - seg_start >= min_segment_duration * 0.3:
            segments.append((seg_start, seg_end, seg_freq))

    # If no segments found, return single segment with overall median
    if not segments:
        voiced_freqs = seg_freqs[voiced_mask]
        if len(voiced_freqs) > 0:
            return [(start, end, np.median(voiced_freqs))]
        return []

    return segments


def segment_notes_v3(pitch_path: str, textgrid_path: str, beat_path: str, output_path: str):
    """
    Conservative note segmentation using word boundaries.
    """
    print(f"Loading pitch contour: {pitch_path}")
    times, freqs, confs = load_pitch_contour(pitch_path)
    print(f"  Frames: {len(times)}")

    print(f"Loading words from TextGrid: {textgrid_path}")
    words = parse_textgrid_words(textgrid_path)
    print(f"  Words: {len(words)}")

    print(f"Loading beat info: {beat_path}")
    beat_info = load_beat_info(beat_path)
    min_note_duration = beat_info['sixteenth_note_duration_sec']
    print(f"  Min note duration: {min_note_duration:.3f}s")

    print("\nSegmenting notes (conservative approach)...")
    notes = []

    for word in words:
        word_duration = word['end'] - word['start']

        # Calculate max notes for this word based on duration
        # At least 1, at most 3, based on how many min_note_durations fit
        max_notes = min(3, max(1, int(word_duration / min_note_duration)))

        # For short words (< 2x min duration), always use single note
        if word_duration < min_note_duration * 2:
            max_notes = 1

        # Get pitch segments for this word
        segments = get_pitch_segments(
            times, freqs, confs,
            word['start'], word['end'],
            min_segment_duration=min_note_duration * 1.5,  # Need sustained difference
            semitone_threshold=3.0  # Clear pitch change
        )

        if not segments:
            continue

        # Limit to max_notes by keeping the longest/most significant segments
        if len(segments) > max_notes:
            # Sort by duration, keep longest
            segments = sorted(segments, key=lambda s: s[1] - s[0], reverse=True)[:max_notes]
            # Re-sort by time
            segments = sorted(segments, key=lambda s: s[0])

        # Create notes from segments
        for seg_start, seg_end, seg_freq in segments:
            duration = seg_end - seg_start

            # Enforce minimum duration
            if duration < min_note_duration:
                duration = min_note_duration
                seg_end = seg_start + duration

            midi = hz_to_midi(seg_freq)
            note_name = midi_to_note_name(midi)

            notes.append({
                'start': seg_start,
                'end': seg_end,
                'duration': duration,
                'frequency': seg_freq,
                'midi': midi,
                'note': note_name,
                'word': word['word']
            })

    # Sort by time
    notes.sort(key=lambda x: x['start'])

    # Merge overlapping notes with same pitch
    merged = []
    for note in notes:
        if merged:
            prev = merged[-1]
            # Same pitch and overlapping/adjacent?
            if abs(note['midi'] - prev['midi']) < 1 and note['start'] <= prev['end'] + 0.05:
                # Extend previous note
                prev['end'] = max(prev['end'], note['end'])
                prev['duration'] = prev['end'] - prev['start']
                if note['word'] != prev['word']:
                    prev['word'] = prev['word']  # Keep first word
                continue
        merged.append(note)

    print(f"  Words processed: {len(words)}")
    print(f"  Notes created: {len(merged)}")
    print(f"  Notes per word: {len(merged)/len(words):.2f}")

    # Write output
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write("start\tend\tduration\tfrequency\tmidi\tnote\tword\n")
        for n in merged:
            f.write(f"{n['start']:.3f}\t{n['end']:.3f}\t{n['duration']:.3f}\t"
                   f"{n['frequency']:.1f}\t{n['midi']:.1f}\t{n['note']}\t{n['word']}\n")

    # Statistics
    durations = [n['duration'] for n in merged]
    unique_notes = set(n['note'] for n in merged)

    print(f"\nNote statistics:")
    print(f"  Total notes: {len(merged)}")
    print(f"  Unique pitches: {len(unique_notes)}")
    print(f"  Duration range: {min(durations):.3f}s - {max(durations):.3f}s")
    print(f"  Mean duration: {np.mean(durations):.3f}s")

    # Notes per word distribution
    word_note_counts = {}
    for n in merged:
        w = n['word']
        word_note_counts[w] = word_note_counts.get(w, 0) + 1

    count_dist = {}
    for count in word_note_counts.values():
        count_dist[count] = count_dist.get(count, 0) + 1

    print(f"\nNotes per word distribution:")
    for count in sorted(count_dist.keys()):
        print(f"  {count} note(s): {count_dist[count]} words")

    print(f"\n✅ Saved to: {output_path}")

    return merged


def main():
    parser = argparse.ArgumentParser(description="Conservative note segmentation (v3)")
    parser.add_argument("-p", "--pitch", default="pitch_contour_v2.csv",
                        help="Path to pitch contour CSV")
    parser.add_argument("-t", "--textgrid", default="alignment_output/chorus.TextGrid",
                        help="Path to TextGrid file")
    parser.add_argument("-b", "--beats", default="beat_info.json",
                        help="Path to beat info JSON")
    parser.add_argument("-o", "--output", default="raw_notes_v3.txt",
                        help="Output file")
    args = parser.parse_args()

    segment_notes_v3(args.pitch, args.textgrid, args.beats, args.output)


if __name__ == "__main__":
    main()
