# ADR 0513 — Delivery flip planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 29.02

## Context

Phase 29 is a deskew, delivery-flip, deband, and rumble-cleanup
suite. Editors need a Web-safe planner that, given source width /
height / frame rate / duration plus a caller-declared flip enum
(horizontal, vertical, or both), emits a deterministic FFmpeg
7.1.5 `hflip` and/or `vflip` graph without inventing selfie-mirror
or EXIF-mirror detection, and without substituting
`delivery_orientation` `transpose` (including a `clock,clock`
180° chain), arbitrary-angle `rotate`, `social_fit` scale/crop, or
`letterbox_crop`. When no legal flip spec remains, the planner
returns `insufficientFlipSpec` and an empty filter graph — it
never passes the source through as an already-flipped master.
Width and height are never swapped. The work belongs in
`packages/studio_interchange/lib/src/delivery_flip/`.
`letterbox_crop/`, `privacy_blur/`, `delivery_watermark/`,
`delivery_orientation/`, `master_qc/`, `deliverable_matrix/`,
`export_budget/`, `render/`, `review/`, `roundtrip/`, `archive/`,
`formats/`, and `studio_motion_fx` `social_fit/` /
`delivery_bumpers/` were left untouched. Isolated replay kept dest
barrel order (ending in `delivery_orientation` after 28.02) and
only appended `export 'src/delivery_flip/delivery_flip.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 29.05). Dest was still at the clone's unique parent
`b9fd4e7` when the files were copied onto the current tip; the
clone SHA was not fast-forwarded.

## Decision

1. **`DeliveryFlipPlanner`** accepts a `DeliveryFlipRequest`
   (optional already-resolved preset) and compiles a
   `DeliveryFlipPlan` with an `hflip` / `vflip` graph ending at
   pad `vout`. Filter options were checked against this machine's
   FFmpeg 7.1.5 `ffmpeg -h filter=hflip` / `vflip` (no geometry
   parameters). The planner does not spawn FFmpeg, does not invent
   auto-mirror or EXIF results, does not read the clock, and does
   not use a RNG. It never writes timeline `enable=` expressions
   or `passthrough`. Missing legal flip yields `ok=false`, empty
   `filterGraph`, and `insufficientFlipSpec`. `report_only` with a
   legal flip is `ok=true` with an empty graph and only echoes the
   clamped flip summary (including unchanged output width/height).
   When the request has no explicit flip and the preset supplies a
   default, the plan records info `flipFromPresetDefaults`.

2. **Four catalogued presets** (both-axes chain locked as
   `hflip,vflip` then `format=yuv420p`; output size always equals
   source size):

   - `mirror_horizontal` —
     `[0:v]hflip,format=yuv420p[vout]`
   - `mirror_vertical` —
     `[0:v]vflip,format=yuv420p[vout]`
   - `mirror_both` —
     `[0:v]hflip,vflip,format=yuv420p[vout]`
   - `report_only` — empty filter graph; legal flip is echoed
     (for example horizontal 640×360) but never rendered as a
     flipped master

3. **`studio_interchange.dart`** on dest keeps the existing order
   and appends only
   `export 'src/delivery_flip/delivery_flip.dart';` after
   `delivery_orientation`. This module only **plans a
   caller-declared delivery mirror**; it does not replace
   orientation, social-fit, or letterbox crop.

4. **`tools/local_render_ai/delivery_flip_e2e.sh`** (mode
   `100755`) synthesizes a 640×360 asymmetric L-marker plate
   (red horizontal arm, green vertical arm) with no EXIF /
   rotate / mirror tags, plans all four presets plus an
   empty-spec reject, renders only the applying graphs with real
   FFmpeg 7.1.5, contrasts `hflip`/`vflip` against a
   `transpose=dir=clock,transpose=dir=clock` 180° reference, and
   measures output size, duration / frame count, A/V offset, and
   marker-azimuth RGB. Temporary media lives under a `mktemp`
   `/tmp/studio_delivery_flip_e2e.*` workdir and is removed on
   exit. The official script was not modified for this replay.

## Consequences

- New `lib/src/delivery_flip/` sources and
  `test/delivery_flip_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p29-delivery-flip` @
  `f22bb1ae110619dfac4a7a715f5513995540dde3` onto dest HEAD
  `b9fd4e7376eb96e685c75e62820131a0eb88f987` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **267**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **284/284**
    (live dest baseline 267 + **17/17** in
    `delivery_flip_test.dart`)
  - `bash tools/local_render_ai/delivery_flip_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. L-marker
    source 640×360, **8.000 s / 240 frames**, A/V offset
    **0.000 s**. All flip outputs keep 640×360 / 8.000 s /
    240 f / A/V offset 0.000 s (no width/height swap). Source
    red (80,20) RGB (223,30,32), green (20,80) RGB (30,222,62):
    - `mirror_horizontal`: red @(559,20), green @(619,80);
      180°-expected loci remain background (31,46,78)
    - `mirror_vertical`: red @(80,339), green @(20,279);
      180°-expected loci remain background
    - `mirror_both`: red @(559,339), green @(619,279) —
      opposite diagonal; not the same as a lone hflip or vflip
    - `hflip` and `vflip` each differ from the 180°
      `clock,clock` reference at **22400** pixels, proving
      mirror ≠ rotation
    - `report_only`: empty graph, echoes horizontal 640×360,
      not rendered as a flipped deliverable
    - empty spec: `insufficientFlipSpec`, no pass-through
      graph, not rendered
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `transpose` / `rotate` / `social_fit` /
  `letterbox_crop` stand-ins, no `enable=` / `passthrough`, no
  auto-EXIF or selfie-mirror detection, must-not-modify trees
  untouched, public 87-task counts stay 0/62/12/13 (XD 0/8/1/1),
  LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `f22bb1ae110619dfac4a7a715f5513995540dde3`, unmodified, push
  URL DISABLED.
