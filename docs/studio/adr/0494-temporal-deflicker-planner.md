# ADR 0494 — Temporal deflicker planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 25.03

## Context

Phase 25 is a social-fit and footage-repair suite: social-frame
adaptation, region privacy blur / mosaic, temporal deflicker, and
impulse declick. Editors need a Web-safe planner that, given
geometry, frame rate, duration, and an optional normalized
per-frame luma series, emits a deterministic FFmpeg 7.1.5
`deflicker` graph for lighting flicker without spawning FFmpeg,
without inventing motion, and without impersonating broadcast
legalize, LUT, tone-map, or denoise (`hqdn3d` / `nlmeans`). The
work belongs in
`packages/studio_color_hdr/lib/src/deflicker/`.
`scopes/`, `broadcast_legalize/`, `look_match/`, `batch_match/`,
`color_match/`, `color_lut.dart`, `tonemap.dart`, and `optical/`
were left untouched. Isolated replay kept dest barrel order
(ending in `broadcast_legalize` after 24.03) and only appended
`export 'src/deflicker/deflicker.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals; caps use `(1 << 53) - 1`), must not claim a reserved
ADR number in the originating clone, and must not wire the
default workbench (reserved for 25.05).

## Decision

1. **`DeflickerPlanner.plan` / `planPreset`** accepts a
   `DeflickerRequest` (width, height, `frameRate`,
   `durationSeconds`, preset id, optional normalized per-frame
   `frameLuma`) and returns a `DeflickerPlan` with `filterGraph`,
   `filterNames`, `size`, `mode`, `appliedFilter`, `reportOnly`,
   `pixelsUnchanged`, `frameCount`, luma metrics (meanLuma /
   lumaRange / lumaVariance / meanAbsDelta / deltaVariance),
   diagnostics, and `canonicalHash`. The planner does not spawn
   FFmpeg, does not read the clock, and does not use a RNG.

2. **Four catalogued presets.** Filter names were checked against
   this machine's FFmpeg 7.1.5 `ffmpeg -h filter=deflicker` help
   (`size` 2–129, `mode` am / gm / hm / qm / cm / pm / median).
   Repair graphs are of the form `deflicker=size=N:mode=M`.
   Arithmetic mean (`am`) is used for the three repair grades
   because `median` was observed to be nearly ineffective on
   periodic flicker on this binary.

   - `interview_lights` — size=5, mode=`am`
   - `timelapse_smooth` — size=25, mode=`am`
   - `archival_gentle` — size=3, mode=`am`
   - `report_only` — measure only; empty filter graph; pixels
     unchanged

   When no luma series is supplied, a repair preset still emits
   the filter. When a series is present and meanAbsDelta ≤ 1/255,
   the filter is omitted (`DEFLICKER_FLICKER_WEAK`,
   `pixelsUnchanged`). Diagnostic codes:
   `DEFLICKER_INVALID`, `DEFLICKER_UNKNOWN_PRESET`,
   `DEFLICKER_NO_LUMA_SERIES`, `DEFLICKER_LUMA_COUNT_MISMATCH`,
   `DEFLICKER_FLICKER_WEAK`, `DEFLICKER_FLICKER_DETECTED`,
   `DEFLICKER_REPORT_ONLY`.

3. **`studio_color_hdr.dart`** on dest keeps the existing order
   and appends only `export 'src/deflicker/deflicker.dart';`
   after `broadcast_legalize`. This module only **plans temporal
   deflicker**; it does not replace legalize, look-match, or
   scopes. A SHA helper is reused from
   `broadcast_legalize_hash.dart` without editing that tree.

4. **`tools/local_render_ai/deflicker_e2e.sh`** (mode `100755`)
   synthesizes a 160×90 / 24 fps / 48-frame clip (alternating
   64/192 gray plus a fixed red marker at (20,20)–(36,36)),
   plans and applies each preset (plus a weak-flicker path) with
   real FFmpeg 7.1.5, and checks variance / MAD ratios, pixel
   SHA, and marker stability. Temporary media lives under a
   unique `/tmp/studio_deflicker_e2e.XXXXXX` workdir and is
   removed on exit.

## Consequences

- New `lib/src/deflicker/` sources and `test/deflicker_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p25-deflicker` @
  `7380cea468fc1c34a47a37b90a1afee7f8c08493` onto dest HEAD
  `986ddecfc7aafebb6ce40294c8ebcbe59b33873d` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count before
  replay was **204**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **229/229**
    (live dest baseline 204 + **25/25** in
    `deflicker_test.dart`)
  - `bash tools/local_render_ai/deflicker_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`, `7.1.5-0+deb13u1`).
    Source clip 160×90 / 24 fps / 48 frames, alternating 64/192
    plus a stable red marker at (20,20)–(36,36)
    (`source_luma_variance=0.06077138`,
    `source_mean_abs_delta=0.24127344`, pixel SHA
    `sha256:2ef5cfb8e5d7a5895a4d30b69a46ea165ce85cfbc125ec81e0dd5c5bdca35933`;
    marker unmoved on every path):
    - `interview_lights`: `deflicker=size=5:mode=am`; plan hash
      `sha256:d6cd7ba3a4f084edd23ce88c20acfa770bcee4ab9aa5c0fedd47f6b6c8bef8c1`;
      variance ratio 0.08460553, MAD ratio 0.20397845
    - `timelapse_smooth`: `deflicker=size=25:mode=am`; plan hash
      `sha256:855291df4514ffebe3ff2fc200d274f2363f61c69015cb324d5a1698ad9fbe18`;
      variance ratio 0.11488347, MAD ratio 0.04563006
    - `archival_gentle`: `deflicker=size=3:mode=am`; plan hash
      `sha256:755a7e8801b56fb38d3b08557ad878fe651ab98898c3111ece79f63abb89191c`;
      variance ratio 0.14581230, MAD ratio 0.35265791
    - `report_only` and the weak-flicker path: empty filter
      graph, `pixels_unchanged=1`, pixel SHA identical to the
      source
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `look_match`,
  `broadcast_legalize`, and `deflicker` in that order.
