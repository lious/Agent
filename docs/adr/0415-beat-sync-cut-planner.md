# ADR 0415 — Beat-sync cut planner

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 10.02 / @音频

## Context

Editors want music-driven cut grids that snap timeline clips to detected
beats without shipping a cloud model or importing `dart:io` into
`studio_audio_dsp`.

## Decision

1. **Web-safe Dart contracts** (`BeatSyncPolicy` / `BeatSyncPlan` /
   `BeatSyncCutPlanner`) turn beat timestamps into deterministic cut points
   and segment ranges with stable JSON round-trips.
2. **`tools/local_audio_ai/beat_sync_e2e.sh`** synthesizes an 8 s 48 kHz
   120 BPM pulse WAV under `/tmp`, measures inter-beat spacing, and prints
   `E2E OK` only when mean spacing and max error stay within the planner’s
   ±30 ms tolerance.
3. No audio assets or model weights are committed.

## Consequences

- `packages/studio_audio_dsp/lib/` stays Web-safe (zero `dart:io`).
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, or SQLite v9.
