# ADR 0458 — Broadcast and platform pre-delivery Master QC

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 18.02

## Context

Phase 18 targets editing efficiency and delivery quality. A finished
cut needs a deterministic pre-delivery quality check for black frames,
freeze frames, audio-to-video sync drift, true-peak / integrated
loudness errors, and subtitle overflow or safe-area violations, with
jump-to timecodes and a stable exportable report. The work belongs in
`packages/studio_interchange`, stays Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals), and must not claim a
reserved ADR number in the originating clone or touch the default
workbench (reserved for a later assembly increment).

## Decision

1. **`MasterQcProfile`** exposes three built-in delivery presets via
   `byId` / `builtInProfiles`:

   - `youtube_4k_web` — −14 LUFS ±1.5 LU (warning ±1.0 LU), −1.0 dBTP,
     45 ms sync (warning 25 ms), black warn/max 1000/2000 ms, freeze
     warn/max 1500/3000 ms, 5% title-safe insets
   - `short_vertical_social` — the same −14 LUFS target with a wider
     ±2.0 LU window, shorter black / freeze budgets (400/800 ms and
     600/1200 ms), and tighter vertical safe areas (8% sides, 15%
     top, 22% bottom)
   - `broadcast_ebu_r128` — −23 LUFS ±1.0 LU (warning ±0.5 LU),
     −1.0 dBTP, 25 ms sync (warning 16 ms), 400/1000 ms black and
     freeze budgets, and EBU 10% title-safe insets

   Custom profiles reject inverted warn/max thresholds and non-finite
   or out-of-range values. Canonical JSON folds `-0.0` and round-trips
   with lexicographic keys.

2. **`MasterQcAnalyzer`** consumes a `MasterQcProbeInput` of frame
   luma or pre-merged segments, an A/V offset, audio true-peak /
   loudness segments, and subtitle boxes against a profile. It
   deterministically detects five categories — `blackFrame`,
   `freezeFrame`, `avSyncDrift`, `audioClippingLoudness`, and
   `subtitleBounds` — and grades each finding `blocker`, `warning`,
   or `info`. Short head / tail black is recorded as `info`. Each
   issue carries a measured value, threshold, SMPTE jump-to
   timecode (`HH:MM:SS:FF`), and a remediation. Shuffled probe
   inputs produce an identical issue list (severity desc, then
   start, category, code, and id).

3. **`MasterQcReport`** derives `pass` / `warn` / `fail` from the
   highest severity, rolls up counts for all five categories, and
   exports key-sorted canonical JSON plus a byte-stable
   `toMarkdown()` report (including a trailing newline). This is a
   probe-driven planner; it does not decode media or spawn FFmpeg.

## Consequences

- `packages/studio_interchange/lib/` stays zero `dart:io`. New
  `lib/src/master_qc/` sources contain no `0x7fff…` or `1 << 63`
  literals. The only `studio_interchange.dart` change is one
  appended `export 'src/master_qc/master_qc.dart';`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p18-master-qc` @
  `799ff0addc3026b7b4be793842ab7fecbe49884c` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **157/157** (existing
    142 + 15 new `master_qc_test.dart` cases)
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_interchange/lib/src/master_qc/`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
