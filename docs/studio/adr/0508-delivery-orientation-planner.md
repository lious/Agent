# ADR 0508 — Delivery orientation planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 28.02

## Context

Phase 28 is a freeze-hold, sharpen, orientation, and A/V-delay
suite. Editors need a Web-safe planner that, given source width /
height / frame rate / duration plus a caller-declared 90°-class
orientation enum, emits a deterministic FFmpeg 7.1.5 `transpose`
graph without inventing automatic landscape / portrait or EXIF /
gravity detection, and without substituting `social_fit`
scale/crop, `letterbox_crop`, arbitrary-angle `rotate`, or bumper
orientation enums. When no legal orientation spec remains, the
planner returns `insufficientOrientationSpec` and an empty filter
graph — it never passes the source through as an already-corrected
master. The work belongs in
`packages/studio_interchange/lib/src/delivery_orientation/`.
`letterbox_crop/`, `privacy_blur/`, `delivery_watermark/`,
`master_qc/`, `deliverable_matrix/`, `export_budget/`, `render/`,
`review/`, `roundtrip/`, `archive/`, `formats/`, and
`studio_motion_fx` `social_fit/` / `delivery_bumpers/` were left
untouched. Isolated replay kept dest barrel order (ending in
`delivery_watermark` after 27.02) and only appended
`export 'src/delivery_orientation/delivery_orientation.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 28.05). Dest had already moved past the clone's
unique parent `595982e` (through 28.04 then 28.01), so file
contents were copied onto the current tip rather than
fast-forwarding the clone SHA.

## Decision

1. **`DeliveryOrientationPlanner`** accepts a
   `DeliveryOrientationRequest` (optional already-resolved
   preset) and compiles a `DeliveryOrientationPlan` with a
   `transpose` graph ending at pad `vout`. Filter options were
   checked against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=transpose` (`dir` `cclock_flip`|`clock`|
   `cclock`|`clock_flip` (0–3); `passthrough`
   `none`|`portrait`|`landscape`). Every `dir` is a 90°-class
   transpose and swaps width and height. The planner does not
   spawn FFmpeg, does not invent auto-orientation or EXIF
   results, does not read the clock, and does not use a RNG.
   `passthrough=portrait|landscape` is emitted only when the
   caller explicitly requests it; `passthrough=none` is never
   written. If a 180° chain is requested together with
   passthrough, the planner warns `passthroughIgnoredFor180` and
   does not emit passthrough (each step could independently skip
   and leave the picture unrotated). Missing legal orientation
   yields `ok=false`, empty `filterGraph`, and
   `insufficientOrientationSpec`. `report_only` is `ok=true`
   with an empty graph and only echoes the clamped orientation
   summary (including output width/height).

2. **Four catalogued presets:**

   - `rotate_clock_90` —
     `[0:v]transpose=dir=clock,format=yuv420p[vout]`;
     640×360 → 360×640
   - `rotate_cclock_90` —
     `[0:v]transpose=dir=cclock,format=yuv420p[vout]`;
     same width/height swap
   - `rotate_180_via_clock_flip_pair` — documented chain
     `[0:v]transpose=dir=clock,transpose=dir=clock,format=yuv420p[vout]`
     (two swaps restore source size). A pair of `clock_flip` or
     `cclock_flip` is a no-op on this 7.1.5 binary and is not
     used, despite the historical preset id.
   - `report_only` — empty filter graph; legal orientation is
     echoed (for example clock 360×640) but never rendered as a
     corrected master

3. **`studio_interchange.dart`** on dest keeps the existing order
   and appends only
   `export 'src/delivery_orientation/delivery_orientation.dart';`
   after `delivery_watermark`. This module only **plans a
   caller-declared delivery transpose**; it does not replace
   social-fit, letterbox crop, or delivery watermark.

4. **`tools/local_render_ai/delivery_orientation_e2e.sh`** (mode
   `100755`) synthesizes a 640×360 L-marker plate with no EXIF /
   rotate tags, plans all four presets plus an empty-spec reject,
   renders only the applying graphs with real FFmpeg 7.1.5, and
   measures output size, duration / frame count, A/V offset, and
   marker-azimuth RGB. Temporary media lives under a `mktemp`
   `/tmp/studio_delivery_orientation_e2e.*` workdir and is
   removed on exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/delivery_orientation/` sources and
  `test/delivery_orientation_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p28-delivery-orientation` @
  `29edd22d6140ce4690c3f0e464eb9cf42dfb15cb` onto dest HEAD
  `36de1cbd927f7b95c5b8a0046ec5c502c08f7fa2` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **249**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **267/267**
    (live dest baseline 249 + **18/18** in
    `delivery_orientation_test.dart`)
  - `bash tools/local_render_ai/delivery_orientation_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. L-marker
    source 640×360, **8.000 s / 240 frames**, A/V offset
    **0.000 s**:
    - `rotate_clock_90`: output 360×640 / 8.000 s / 240 f;
      red arm (223,30,32) at (329,80), green (30,222,62) at
      (269,20) — 90° clockwise, width/height swapped
    - `rotate_cclock_90`: output 360×640; red at (20,549),
      green at (80,609) — 90° counter-clockwise
    - `rotate_180_via_clock_flip_pair`: output restored
      640×360; red at (549,329), green at (609,269) —
      opposite corner
    - `report_only`: empty graph, echoes clock 360×640, not
      rendered as a corrected deliverable
    - empty spec: `insufficientOrientationSpec`, no
      pass-through graph, not rendered
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `social_fit` / `letterbox_crop` / `rotate` /
  bumper stand-ins, no auto-EXIF detection, must-not-modify
  trees untouched, public 87-task counts stay 0/62/12/13
  (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `29edd22d6140ce4690c3f0e464eb9cf42dfb15cb`, unmodified, push
  URL DISABLED.
