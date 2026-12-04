# ADR 0469 — Scene-cut detector and shot-split planner

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 20.02

## Context

Phase 20 targets vocal repair, scene-cut detection, timeline health,
and multi-version delivery. Editors need a deterministic planner that
can turn a per-frame change series into hard cuts and dissolves, drop
flash-white / flash-black false positives and too-short shots, and
then emit a seamless shot table, NLE split actions, and FFmpeg slice
commands that can be executed outside the workbench.

The earlier `SceneCutSplitPlanner` / `SceneCutSplitPlan` in
`src/scene_detect/` already consume an *already-detected* cut list
and split a clip onto those points. Those types are barrel-exported,
so this increment must not reuse those names or modify
`scene_detect_test.dart`. The work belongs in
`packages/studio_nle_ops` plus a local E2E script, stays Web-safe in
library and test code (no `dart:io`, no dart2js-unsupported 64-bit
integer literals), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench (reserved
for a later assembly increment). The planner does not run FFmpeg
itself.

## Decision

1. **Public type names.** The new planner and plan are
   `SceneCutDetectorPlanner` and `SceneCutDetectorPlan`. They
   complement, and do not replace, the earlier
   `SceneCutSplitPlanner` / `SceneCutSplitPlan`. The only
   `studio_nle_ops.dart` change is one appended
   `export 'src/scene_cut_split/scene_cut_split.dart';`.

2. **`SceneCutConfig`** exposes three bilingual sensitivity grades
   via `builtInPresets` / `forPreset` / `byId`:

   - `fast_cut_music_video` — scene threshold 0.24, dissolve 0.10,
     minimum shot 500 ms, flash debounce 120 ms
   - `standard_editorial` — scene threshold 0.35, dissolve 0.14,
     minimum shot 1000 ms, flash debounce 200 ms
   - `conservative_long_take` — scene threshold 0.50, dissolve 0.20,
     minimum shot 2500 ms, flash debounce 300 ms

   Frame rates, including NTSC fractions, are canonicalized. Illegal
   thresholds, fps, and luma guardrails are rejected.

3. **`SceneCutDetectorPlanner`** takes strictly monotonic
   `FrameChangeSample`s (frame index, timestamp, scene score, luma)
   and produces a `SceneCutDetectorPlan` with frame-aligned
   `DetectedSceneCut`s (`hardCut` / dissolve with a span), a
   suppressed-candidate list, a seamless shot table covering
   `[0, sourceDurationMs]`, `NleClipSplitAction`s, and deterministic
   `FfmpegShotSliceCommand`s. Off-grid timestamps snap to the fps
   frame boundary. Flash pulses inside the debounce window are
   dropped unless the extreme luma is a genuine cut. Short competing
   pulses are suppressed as `too_short_shot`, keeping the higher
   score in a tight window. All models round-trip through
   lexicographic canonical JSON. The planner never touches the
   filesystem.

4. **`tools/local_render_ai/scene_cut_split_e2e.sh`** (mode `100755`)
   synthesizes a 9.000 s 30 fps 320×240 four-shot hard-cut MP4 under
   `/tmp/studio_scene_cut_e2e.*`, extracts per-frame FFmpeg `scdet` /
   `scene` / luma scores, runs `SceneCutDetectorPlanner` with
   `standard_editorial`, slices the four shots with the planner's
   FFmpeg commands, and probes durations and frame counts. A `trap`
   deletes the temporary directory on exit. No media is written into
   the repository.

   Independent E2E, observed 2026-12-04 (Asia/Shanghai): FFmpeg
   7.1.5-0+deb13u1; source `9.000000 s` / 30 fps / 270 frames
   (`h264` + `aac` 48 kHz); three `hardCut`s at `2000 ms` /
   `4500 ms` / `7000 ms` (scores `0.648431`, `0.87401`,
   `0.992941`), each with error `0 ms`; four shots
   `2000 / 2500 / 2500 / 2000 ms`; 11 suppressed candidates.
   Sliced probes: `shot_001` `2.000000 s` / 60 frames / 48840
   bytes, `shot_002` `2.500000 s` / 75 frames / 49255 bytes,
   `shot_003` `2.500000 s` / 75 frames / 65400 bytes, `shot_004`
   `2.000000 s` / 60 frames / 224259 bytes; every duration error
   `0.000000 s`. Script printed `E2E OK`. The workdir under `/tmp`
   was removed by the exit trap.

## Consequences

- `packages/studio_nle_ops/lib/` stays zero `dart:io`. New
  `lib/src/scene_cut_split/` sources and
  `test/scene_cut_split_planner_test.dart` contain no `0x7fff…` or
  `1 << 63` literals. Existing `scene_detect` sources and
  `scene_detect_test.dart` were not modified. A coexistence test
  confirms the earlier planner remains exported and callable.
- This increment does not wire chrome into the default workbench
  and does not alter the NLE inverse-operation main path.
- Independent verification after isolated replay of
  `/workspace/studio-p20-scene-cut` @
  `544d51f0860ae79b8bdee5b7f4476ba668f2dfca` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_nle_ops`: 0 issues
  - `dart test packages/studio_nle_ops`: **186/186** (existing
    169 + 17 new `scene_cut_split_planner_test.dart` cases)
  - `bash tools/local_render_ai/scene_cut_split_e2e.sh`:
    **E2E OK** (metrics above)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_nle_ops/lib/src/scene_cut_split/` and
    `packages/studio_nle_ops/test/scene_cut_split_planner_test.dart`
  - E2E media stayed under `/tmp/` and was cleaned up; none was
    left in the repo
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched. The E2E
    script mode is `100755`.
