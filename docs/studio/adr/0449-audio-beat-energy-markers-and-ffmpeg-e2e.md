# ADR 0449 — Audio beat / energy detector, BeatMarkerTrack snap, and FFmpeg 120 BPM E2E

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 16.01 / @音频

## Context

Phase 16 needed a Web-safe Dart planner that detects drum / energy
peaks from interleaved PCM, estimates BPM, annotates downbeats, and
exposes time-snap plus cut-point helpers on a marker track — plus a
real FFmpeg 7.1.5 E2E against a known 120 BPM kick train. The work
must not import `dart:io` into `packages/studio_audio_dsp/lib`, must
not use Dart2JS-unsafe int64-max sentinels, and must not collide
with the pre-existing `BeatMarker` / `BeatMarkerDetector` /
`BeatSyncCutPlanner` symbols. Default-workbench chrome is reserved
for Increment 16.05. Temporary E2E files stay under `/tmp/`.

## Decision

1. **`AudioBeatEnergyConfig`** stores analysis `windowSize` /
   `hopSize` (defaults 1024 / 256), `sensitivity` in `[0, 1]`
   (default 0.5), `minBeatIntervalMs` (default 200), a
   `BeatTimeSignature` (`fourFour` / `threeFour`), and a BPM search
   band (default `60..200`, absolute guard `20..400`).
   **`AudioBeatEnergyDetector.detect`** downmixes interleaved PCM in
   `-1..1`, computes a Hann-windowed short-time energy envelope and
   a low-weighted radix-2 spectral flux, peak-picks onsets, estimates
   BPM from inter-onset intervals plus onset autocorrelation
   (octave-folded into the configured range), and annotates
   downbeats from the meter. Silence, DC, or short buffers return an
   empty track with `estimatedBpm == 0` (never NaN). Illegal sample
   rate, channel layout, or non-finite PCM throw `ArgumentError`.

2. **`BeatMarkerItem`** / **`BeatMarkerTrack`** hold ordered markers
   with energy and confidence. `snapToNearestBeat` /
   `snapTimeToNearestBeatMs` return the nearest marker (or time)
   inside a window, or `null` when the window misses.
   `selectCutPoints` filters by energy, confidence, spacing, and
   meter. Config, item, and track documents have a fixed JSON key
   order and a byte-identical canonical round-trip.

3. **E2E** `tools/local_render_ai/beat_energy_markers_e2e.sh` (mode
   `100755`) synthesizes a 48 kHz mono 6.000 s 120 BPM kick train
   with this box's FFmpeg 7.1.5, runs the detector on the PCM, and
   checks estimated BPM in `118..122`, beat count 12, alignment
   ≤ 25 ms, 4/4 downbeats near `0 / 2000 / 4000 ms`, snap hit /
   miss, and canonical JSON. Temporary files stay under
   `/tmp/studio_p16_beat_energy_markers_e2e`. The Dart planner
   itself does not spawn FFmpeg; only the E2E script does. The
   script's ephemeral runner may import `dart:io`; library code
   does not.

## Consequences

- `packages/studio_audio_dsp/lib/` stays zero `dart:io`. New
  `lib/src/beat_markers/` sources contain no `0x7fff…` or
  `1 << 63` literals. The only `studio_audio_dsp.dart` change is
  one appended `export 'src/beat_markers/beat_markers.dart';`.
- This is a planner plus a certification script. It does not write
  markers onto the user's timeline or wire chrome into the default
  workbench (reserved for Increment 16.05).
- Independent verification after isolated replay of
  `/workspace/studio-p16-beat-energy-markers` @
  `4b3b0033f8234e78bf296291d9ac78304cc0d9fa` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **196/196** (existing 173 +
    23 new `beat_energy_markers_test.dart` cases)
  - `bash tools/local_render_ai/beat_energy_markers_e2e.sh`:
    **E2E OK** (FFmpeg 7.1.5, 48 kHz mono 6.000 s `pcm_s16le`;
    estimated BPM `120.01` in `118..122`; 12 beats;
    `maxAlignmentErrorMs=4.123` ≤ 25 ms; 4/4 downbeats at
    `4.12 / 2004.12 / 4004.12` ms). Temporary files only under
    `/tmp/studio_p16_beat_energy_markers_e2e`.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_audio_dsp/lib/src/beat_markers/`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. Both source clones were left untouched.
