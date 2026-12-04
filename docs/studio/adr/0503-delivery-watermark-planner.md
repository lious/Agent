# ADR 0503 — Delivery watermark planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 27.02

## Context

Phase 27 is a master-delivery bookend and finish-polish suite:
single-stream video bookend fades, persistent delivery watermark,
Kelvin white-balance apply, and program-level audio bookend
fades. Editors need a Web-safe planner that, given frame geometry
plus caller-provided text and/or logo geometry, emits a
deterministic FFmpeg 7.1.5 `drawtext` and/or `overlay` graph for
a **persistent full-program watermark** without inventing logo
detection boxes, without auto-finding a corner bug, and without
substituting timed `delivery_bumpers` cards or `caption_burnin`
ASS. The work belongs in
`packages/studio_interchange/lib/src/delivery_watermark/`.
`letterbox_crop/`, `privacy_blur/`, `master_qc/`,
`deliverable_matrix/`, `export_budget/`, `render/`, `review/`,
`roundtrip/`, `archive/`, and `formats/` were left untouched;
`studio_motion_fx` `delivery_bumpers/` and `caption_burnin/` were
not modified. Isolated replay kept dest barrel order (ending in
`letterbox_crop` after 26.02) and only appended
`export 'src/delivery_watermark/delivery_watermark.dart';`. The
increment must stay Web-safe (no `dart:io`, no dart2js-unsupported
64-bit integer literals; caps use `(1 << 53) - 1`), must not claim
a reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for 27.05).

## Decision

1. **`DeliveryWatermarkPlanner`** accepts a
   `DeliveryWatermarkRequest` with optional text payload and/or
   logo geometry (or preset defaults). Missing both yields
   `ok=false`, issue code `insufficientWatermarkPayload`, and an
   empty `filterGraph` so the source is never silently passed
   through as watermarked. The planner does not spawn FFmpeg,
   does not invent detection boxes, does not read the clock, and
   does not use a RNG. `report_only` echoes clamped geometry /
   payload with an empty graph.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=drawtext` / `-h filter=overlay`:

   - `corner_bug_text` — lower-right `drawtext` (`© Studio`,
     fontsize 24, white @ 0.55, box `black@0.35`)
   - `center_watermark` — centered `drawtext` (`WATERMARK`,
     fontsize 48, white @ 0.35)
   - `lower_right_logo` —
     `[0:v][wm_logo]overlay=x=…:y=…:format=yuv420`
   - `report_only` — empty filter graph; payload echoed only

   Text + logo may be chained
   (`[0:v]drawtext…[wm_txt];[wm_txt][wm_logo]overlay…[vout]`).
   Default font family is `DejaVu Sans`; callers may supply
   `fontfile`. Overflow insets clamp with
   `geometryClamped` / `geometrySnappedEven` warnings.

3. **`studio_interchange.dart`** on dest keeps the existing order
   and appends only
   `export 'src/delivery_watermark/delivery_watermark.dart';`
   after `letterbox_crop`. This module only **plans persistent
   delivery watermarks**; it does not replace bumpers, caption
   burn-in, privacy blur, or letterbox crop.

4. **`tools/local_render_ai/delivery_watermark_e2e.sh`** (mode
   `100755`) synthesizes a 640×360 / 8.000 s solid plate plus a
   known magenta logo PNG, plans and composites text / logo /
   chain / overflow paths with real FFmpeg 7.1.5 using
   `/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf`, and measures
   non-watermark vs watermark region MAD, size / duration /
   frames / A/V offset, plus `report_only` / empty-payload honesty.
   Temporary media lives under a `mktemp`
   `/tmp/studio_delivery_watermark_e2e.*` workdir and is removed
   on exit.

## Consequences

- New `lib/src/delivery_watermark/` sources and
  `test/delivery_watermark_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p27-delivery-watermark` @
  `bd50b76b9ee9744d829aa000dd89be9e314eedb0` onto dest HEAD
  `bbd27532199f4dcf1cad3ab486a787dc935c1be9` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **233**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **249/249**
    (live dest baseline 233 + **16/16** in
    `delivery_watermark_test.dart`)
  - `bash tools/local_render_ai/delivery_watermark_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). The official script was not modified.
    Deliverables 640×360 / 8.000 s / 240 frames / av_offset
    0.000 s:
    - `corner_bug_text`: UL MAD **0.0000**, LR MAD **5.3051**
    - `center_watermark`: center MAD **7.4465**, UL MAD
      **0.0000**
    - `lower_right_logo`: overlay MAD **124.5833**, mean RGB
      ≈ (253, 0, 167); UL MAD **0.0000**
    - `report_only` / `empty_payload`
      (`insufficientWatermarkPayload`) not rendered as
      watermarked deliverables
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no bumper / caption-burnin / logo-detection
  stand-ins, public 87-task counts stay 0/62/12/13 (XD
  0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `bd50b76b9ee9744d829aa000dd89be9e314eedb0`, unmodified, push
  URL DISABLED.
