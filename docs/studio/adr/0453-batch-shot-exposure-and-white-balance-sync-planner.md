# ADR 0453 — Batch shot exposure and white-balance sync planner

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 17.02

## Context

Phase 17 targets batch production. Multi-shot sequences often need a
shared exposure and white-balance baseline without baking pixels in
the workbench or silently over-correcting skin tones. The work belongs
in `packages/studio_color_hdr`, stays Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals), and must not claim a
reserved ADR number in the originating clone or touch the default
workbench (reserved for Increment 17.05).

## Decision

1. **`ShotExposureWhiteBalanceStats`** summarizes one shot from an
   RGB buffer or sample list (`fromRgbBuffer` / `fromRgbSamples` /
   `fromNormalizedRgb` / `fromRgb8`). It records per-channel mean and
   standard deviation, an estimated correlated color temperature in
   Kelvin (McCamy / Rec.709 xy, clamped to 2000–12000 K), a CIE 1960
   Duv tint in `-100..+100`, exposure EV relative to 18% gray,
   P10 / P50 / P90 luma percentiles, and a Rec.709 skin-pixel ratio
   along the 123° I-line ± 10°. Construction folds `-0.0` and rejects
   empty identifiers, inverted percentiles, out-of-range CCT / tint /
   EV, and non-finite channels.

2. **`BatchColorSyncPlanner`** plus **`BatchColorSyncConfig`** match
   a hero shot to N target shots and emit a **`ShotColorSyncCorrection`**
   per target: temperature and tint offsets, exposure EV compensation,
   and contrast gain. High skin-pixel ratios attenuate large white-
   balance moves (`skinProtectionApplied`). A per-dimension clamp caps
   a single step (`clampedDimensions`). Each correction reports a
   `confidenceScore`, bilingual structured warnings, and pre / post
   composite color deltas (`colorDeltaBefore` / `colorDeltaAfter`,
   plus `convergenceRatio`).

3. **`BatchColorSyncReport`** sorts corrections by `shotId` so a
   shuffled input list serializes to the same bytes, aggregates mean
   and max color-delta convergence, and stores a lexicographic JSON
   key order that rejects `NaN` / `Infinity` and rewinds identically.

## Consequences

- `packages/studio_color_hdr/lib/` stays zero `dart:io`. New
  `lib/src/batch_match/` sources contain no `0x7fff…` or `1 << 63`
  literals. The only `studio_color_hdr.dart` change is one appended
  `export 'src/batch_match/batch_match.dart';`.
- This is a planner. It does not bake a grade onto pixels, spawn a
  color-managed renderer, or wire chrome into the default workbench
  (reserved for Increment 17.05).
- Independent verification after isolated replay of
  `/workspace/studio-p17-batch-color-match` @
  `c0041da9ad289afed0a448ce284314b7fa22e018` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **156/156** (existing 133
    + 23 new `batch_color_match_test.dart` cases)
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_color_hdr/lib/src/batch_match/`
  - The source clone was left untouched.
