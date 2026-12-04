# ADR 0468 — Dialogue cleanup and mastering chain planner

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 20.01

## Context

Phase 20 targets vocal repair, scene-cut detection, timeline health,
and multi-version delivery. Spoken-word tracks often arrive with
plosive rumble, sibilance, room or wind noise, and inconsistent
loudness, so editors need a deterministic planner that can turn a
diagnostic profile plus a catalogued starting point into a validated
FFmpeg 7.1.5 `-af` graph and then prove the chain on a real render.
The work belongs in `packages/studio_audio_dsp` plus a local E2E
script, stays Web-safe in `lib/` (no `dart:io`, no
dart2js-unsupported 64-bit integer literals), must not claim a
reserved ADR number in the originating clone, and must not wire the
default workbench (reserved for a later assembly increment). The
planner does not run FFmpeg itself and does not enable a limiter on
a default export path — callers opt in by compiling a
`DialogueCleanupPlan`.

## Decision

1. **`DialogueCleanupPreset`** exposes four bilingual catalog entries
   via `catalog` / `byId` / `fromId`:

   - `podcast_close_mic` — 80 Hz high-pass, mid de-ess at 7 kHz,
     presence at 3.5 kHz, target −16 LUFS / −1.0 dBTP (no `afftdn`)
   - `interview_room_reverb` — tighter gate plus mild `afftdn`
     (10 dB / −50 dB floor) for room tone, target −16 LUFS /
     −1.0 dBTP
   - `outdoor_wind_rumble` — cascaded 120 Hz (2× 2-pole) high-pass
     in the 110–130 Hz band, more aggressive gate and `afftdn`,
     target −16 LUFS / −1.0 dBTP
   - `broadcast_voiceover` — tighter compression, stronger de-ess
     at 7.5 kHz, brighter presence, target −14 LUFS / −1.0 dBTP

   Each preset bundles de-plosive, de-esser, noise-gate, clarity EQ,
   and compressor / true-peak limiter stage objects. Out-of-range or
   non-finite parameters are rejected.

2. **`DialogueCleanupPlanner`** adapts a preset to a
   `DialogueDiagnosticProfile` (`integratedLufs`, `truePeakDbTp`,
   `noiseFloorDb`, `lowFreqRumbleDb`, `sibilanceExcessDb`, optional
   `reverbRt60Sec`) without mutating its inputs:

   - high rumble (≥ −18 dBFS) raises the high-pass cutoff by 20 Hz
     and forces a two-stage 2-pole cascade
   - sibilance excess above 3 dB increases the de-ess cut and
     intensity
   - the gate threshold may rise with the noise floor but is kept
     at least 8 dB below integrated LUFS so speech is not gated
   - compressor makeup may rise toward the target LUFS
   - bilingual warnings fire for severe clipping (≥ −0.1 dBTP),
     very low SNR, strong room reverb (RT60 ≥ 0.6 s), strong
     plosives, and strong sibilance

   `compileFilterGraph` emits a deterministic FFmpeg 7.1.5 `-af`
   string in a fixed order: cascaded `highpass`, optional `afftdn`,
   `agate`, clarity `equalizer` bands, de-ess peaking cut plus
   `deesser`, `acompressor`, and `alimiter`. Decibel thresholds are
   compiled to the linear amplitudes FFmpeg 7.1.5 expects. The plan
   also carries a `DialogueImprovementEstimate`. All models
   round-trip through key-ordered canonical JSON.

3. **`tools/local_render_ai/dialogue_cleanup_e2e.sh`** (mode
   `100755`) synthesizes a 6.000 s 48 kHz mono `pcm_f32le` WAV
   (silence plus a 40 Hz rumble, 400/900 Hz voice core, 7 kHz
   sibilance, and a −40 dB noise floor), plans the
   `podcast_close_mic` chain from a matching diagnostic profile,
   renders it with FFmpeg 7.1.5, and asserts band-level
   improvements. Temporary files stay under
   `/tmp/studio_p20_dialogue_cleanup_e2e`.

   Independent E2E, observed 2026-12-04 (Asia/Shanghai): FFmpeg
   7.1.5-0+deb13u1; input `6.000000 s` / 48 kHz / mono; 40 Hz
   rumble `in=-13.100 dB` → `out=-41.900 dB` (`drop=28.800 dB`);
   7 kHz sibilance `in=-13.000 dB` → `out=-33.600 dB`
   (`drop=20.600 dB`); voice 300–1200 Hz `in=-17.300 dB` →
   `out=-18.700 dB` (`drop=1.400 dB`, not collapsed); silence
   floor `in=-44.800 dB` → `out=-72.300 dB` (`drop=27.500 dB`);
   output peak `-9.000 dB` under the `-0.85 dB` guard (ceiling
   −1.0 dBTP). Script printed `E2E OK`.

## Consequences

- `packages/studio_audio_dsp/lib/` stays zero `dart:io`. New
  `lib/src/dialogue_cleanup/` sources contain no `0x7fff…` or
  `1 << 63` literals. The only `studio_audio_dsp.dart` change is one
  appended `export 'src/dialogue_cleanup/dialogue_cleanup.dart';`.
  The E2E script and the package test may import `dart:io`; that
  does not ship in `lib/`. The new test's only int64-max hit is a
  regex that forbids those literals.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p20-dialogue-cleanup` @
  `3445cba90f76d75d118e17355e3b34bfbfe194d9` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **269/269** (existing
    248 + 21 new `dialogue_cleanup_test.dart` cases)
  - `bash tools/local_render_ai/dialogue_cleanup_e2e.sh`:
    **E2E OK** (metrics above)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_audio_dsp/lib/src/dialogue_cleanup/`
  - E2E media stayed under `/tmp/`; none was left in the repo
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched. The E2E
    script mode is `100755`.
