# Phase 6 reviews — 6.01 silence/breath candidates and 6.04 platform loudness

This is a code-layer slice of Increments 6.01 and 6.04 inside
`packages/studio_audio_dsp` only. It does not wire a default-shell
"一键应用" mixer page, does not enable the 4.83 limiter on the default
export path, does not implement 6.02 word-level cut-to-picture, and
does not claim V-024, I-060, or platform content-review acceptance.

## 1. Contract / domain

### 6.01 Silence / breath cut candidates

- `SilenceCandidateDetector` walks planar PCM with a configurable RMS
  window / hop and a dBFS threshold. Quiet runs shorter than
  `minDurationSeconds` are dropped. `prePaddingSeconds` /
  `postPaddingSeconds` shrink the net crop so a little quiet is left
  on either side of speech. A raw region shorter than
  `breathMaxDurationSeconds` is labelled `breath`; longer ones are
  `silence`.
- Every candidate and the result object states
  `analysisMethod: energy-rms-dbfs`,
  `usesAutomaticSpeechRecognition: false`, and
  `claimsSpeakerSeparation: false`. No word timestamps are invented.
- `RippleDeletePlan` lists net-crop intervals, kept segments (original
  and packed indexes), apply-order operations (reverse-chronological
  by default, or chronological with a running shift), inverse
  insert operations, and a structural snapshot (`silence-fill` when
  the removed energy is at the digital floor, otherwise
  `range-only`). `restoreOriginalRanges()` rebuilds a contiguous
  `[0, originalFrames)` coverage. The plan is value-identical across
  repeated runs on the same buffer and config.
- `SilenceFixtures.sineWithSilence` builds the official sine + digital
  silence fixture used by the tests.

### 6.04 Platform loudness planning

- Presets, aligned with the Phase 6 plan and the 4.83 ceiling default:
  YouTube −14 LUFS / −1.0 dBTP, Apple Podcasts −16 LUFS / −1.0 dBTP,
  EBU R128 −23 LUFS / −1.0 dBTP. Target LRA is 11 LU (EBU Tech 3343
  general programme; the plan document does not specify a tighter LRA).
- Pass 1 reuses `LoudnessMeter` for Integrated LUFS and True Peak, and
  computes EBU Tech 3342 LRA plus the BS.1770-4 relative-gate
  threshold (400 ms / 3 s blocks, 100 ms hop, −70 LUFS absolute gate,
  −20 LU LRA relative gate).
- Pass 2 plans the gain `targetLufs - measuredI` and whether a
  true-peak limiter would engage (`measuredTP + gain > ceiling`).
  Silence is a documented no-op. An opt-in `normalizeTwoPass` feeds
  the existing 4.83 `LoudnessNormalizer` (same limiter, manual gain
  is not rewritten).
- FFmpeg `loudnorm` two-pass linear-mode parameters are emitted with
  a fixed key order (`I`, `TP`, `LRA`, `measured_I`, `measured_LRA`,
  `measured_TP`, `measured_thresh`, `offset`, `linear`,
  `print_format`), fixed decimal formatting, `offset=0.00`, and
  `linear=true`. Silence does not produce a filter string.
- `PlatformLoudnessFingerprint` is a lexicographically sorted compact
  JSON payload of the semantic fields (preset, targets, measurements,
  linear mode, gain, limiter flag) plus a SHA-256 hex digest. The
  prefixed `smartRenderCacheFields` map is intended to be merged into
  `CacheFingerprint.compute(parameters: ...)` or `exportConfig`
  without modifying `studio_interchange` in this slice.

## 2. Tests / analysis

`dart analyze packages/studio_audio_dsp` reported 0 issues.
`flutter analyze packages/studio_audio_dsp` reported 0 issues.
`dart test packages/studio_audio_dsp` passed 72/72:

- 54 existing tests still green: 16 Increment 4.83 loudness / limiter /
  normalizer tests (7 in `loudness_meter_test.dart`, 9 in
  `limiter_normalizer_test.dart`) and 38 Phase 5E mixer / EQ /
  compressor / automation / ducking / beat-detector tests.
- 18 new official tests: 8 in `silence_detect_test.dart` (known
  sine+silence ranges, threshold sensitivity, pre/post padding, min
  duration, continuous-sine false-positive upper bound of 0, padding
  that swallows a gap, reversible deterministic ripple plan, honesty
  metadata) and 10 in `platform_loudness_test.dart` (FIPS SHA-256
  vectors, calibration measurement error, YouTube / Apple Podcasts /
  EBU R128 normalize + true-peak ceiling, deterministic `loudnorm`
  argv, fingerprint stability, limiter-engagement planning, silence
  no-op, two-level LRA).

Frozen 4.83 and 5.03 sources and tests were not rewritten.
`task-status.json`, `multidevice-status.json`, `LICENSE.core`, and
SQLite `user_version` were not touched. No `build/`, `.dart_tool/`,
or weight files are committed. The package still has zero
`import 'dart:io'`. ADR numbering is left for merge.
