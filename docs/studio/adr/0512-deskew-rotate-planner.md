# ADR 0512 — Deskew-rotate planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 29.01

## Context

Phase 29 is a deskew, delivery-flip, deband, and rumble-cleanup
suite. Editors need a Web-safe planner that, given frame geometry,
frame rate, source duration, and a caller-declared small angle in
degrees (or a catalogued preset), emits a deterministic FFmpeg
7.1.5 single-stream `rotate` graph that keeps source width and
height (`ow=iw:oh=ih`), without inventing horizon / EXIF /
gravity detection, and without substituting `transpose`,
canvas-expanding rotate, `social_fit`, `hflip` / `vflip`,
`setpts` / `atempo`, or freeze-hold. The work belongs in
`packages/studio_motion_fx/lib/src/deskew_rotate/`. `social_fit/`,
`deinterlace/`, `edit_transitions/`, `stabilization/`,
`auto_reframe.dart`, `platform_safe_zone.dart`, `delivery/`,
`caption_burnin/`, `delivery_bumpers/`, `chroma_key/`, `titles/`,
`thumbnail/`, `masking/`, `matting/`, `bookend_fade/`,
`freeze_hold/`, prefab assets, and `studio_interchange`
`delivery_orientation/` were left untouched. Isolated replay kept
dest barrel order (ending in `freeze_hold` after 28.01) and only
appended `export 'src/deskew_rotate/deskew_rotate.dart';`. The
report-only catalog id is exported as `deskewRotateReportOnlyId`
so it does not clash with other `reportOnlyId` exports; the wire
id remains `report_only`. The increment must stay Web-safe (no
`dart:io`, no dart2js-unsupported 64-bit integer literals; caps
use `(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 29.05). Dest had already moved past the clone's
unique parent `b9fd4e7` through 29.02 / ADR 0513, 29.04 / ADR
0515, then 29.03 / ADR 0514
(`da02389616d605992d21b5e1ef90d572c493df92`), so file contents
were copied onto the current tip rather than fast-forwarding the
clone SHA.

## Decision

1. **`DeskewRotatePlanner`** accepts a `DeskewRotateRequest`
   (optional degree / fill / bilinear overrides) and compiles a
   `DeskewRotatePlan` with a single-stream `rotate` graph, applied
   angle, fill color, bilinear flag, and warnings. The planner
   does not spawn FFmpeg, does not invent horizon or EXIF /
   gravity detection, does not read the clock, and does not use a
   RNG. Filter options were checked against this machine's
   FFmpeg 7.1.5 `ffmpeg -h filter=rotate`
   (`angle`/`a` expression in radians, default `0`;
   `out_w`/`ow`, default `iw`; `out_h`/`oh`, default `ih`;
   `fillcolor`/`c`, default `black`; `bilinear`, default true).
   Locked key order is `a:ow:oh:c:bilinear`. Output size is
   always `ow=iw:oh=ih` (no width/height swap, no canvas expand).
   Export graphs append `format=yuv420p`. A 0° request emits an
   empty graph with warning `zero_angle_empty` and `ok=true`; it
   never silently emits `rotate=a=0`. `report_only` likewise
   emits an empty graph (`report_only_empty`) and leaves pixels
   unchanged. Finite angles outside the inclusive `[-15, 15]`
   degree window are clamped with warning `angle_clamped`.

2. **Sign convention (locked against live FFmpeg 7.1.5, not
   plan §2 prose).** Phase 29 plan §2 said a positive FFmpeg
   `rotate` angle is counterclockwise. That statement is **wrong
   for this binary**. Independent probe on `/usr/bin/ffmpeg`
   7.1.5-0+deb13u1: a red blob in the upper-left quadrant of a
   320×180 plate, after `rotate=a=PI*10/180`, moved right and up
   (centroid 49.50,29.50 → 61.59,11.33) — visual **clockwise**.
   The matching negative expression `a=PI*-10/180` moved it left
   and down (40.78,49.50) — visual **counterclockwise**. The
   official E2E confirms the same mapping on a 640×360 L-marker
   plate. Therefore:

   - Caller-facing / API angles keep the mathematical / visual
     convention: **positive = counterclockwise**.
   - Compiled FFmpeg tokens use `ffmpeg_deg = -api_deg` inside
     the locked spelling `a=PI*<ffmpeg_deg>/180` (never a
     decimal-radian literal). A +1° CCW deskew therefore emits
     `a=PI*-1/180`; a −1° CW deskew emits `a=PI*1/180`.
   - This conversion is not “corrected” back to match plan §2.

3. **Four catalogued presets** (black fill, bilinear=1, export
   `format=yuv420p`):

   - `deskew_ccw_1deg` (API +1°) —
     `rotate=a=PI*-1/180:ow=iw:oh=ih:c=black:bilinear=1,format=yuv420p`
   - `deskew_cw_1deg` (API −1°) —
     `rotate=a=PI*1/180:ow=iw:oh=ih:c=black:bilinear=1,format=yuv420p`
   - `deskew_ccw_2deg` (API +2°) —
     `rotate=a=PI*-2/180:ow=iw:oh=ih:c=black:bilinear=1,format=yuv420p`
   - `report_only` — empty filter graph; pixels unchanged

4. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only
   `export 'src/deskew_rotate/deskew_rotate.dart';` after
   `freeze_hold`. This module only **plans a caller-declared
   same-size deskew rotate**; it does not replace orientation,
   social-fit, or freeze-hold.

5. **`tools/local_render_ai/deskew_rotate_e2e.sh`** (mode
   `100755`) synthesizes a 640×360 / 30 fps / 2.000 s
   asymmetric L + marker plate, plans the four presets plus a
   blue-fill override, renders applying graphs with real FFmpeg
   7.1.5, and measures output size (no W/H swap), duration,
   marker-derived angle (tolerance 0.35°), corner fill, inner
   structure MAD, and `report_only` pixel SHA identity.
   Temporary media lives under a `mktemp`
   `/tmp/studio_deskew_rotate_e2e.*` workdir and is removed on
   exit. The official script was not modified for this replay.

## Consequences

- New `lib/src/deskew_rotate/` sources and
  `test/deskew_rotate_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p29-deskew-rotate` @
  `32ee65ce4c7a203d3ff55856e9292e63410b2ec6` onto dest HEAD
  `da02389616d605992d21b5e1ef90d572c493df92` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count before
  replay was **399**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **430/430**
    (live dest baseline 399 + **31/31** in
    `deskew_rotate_test.dart`)
  - `bash tools/local_render_ai/deskew_rotate_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. Source
    plate 640×360 / 2.000 s / 60 frames, pixel SHA
    `d5049bb4bbfb37dc2b9bef3bd7f2b83727873c21d0f0254f689f542603a6e256`.
    All applying outputs keep 640×360 / 2.000 s (duration error
    0, no W/H swap). Marker-derived angles (tolerance 0.35°):
    - `deskew_ccw_1deg`: measured **+1.0742°** (error 0.0742°);
      corner fill black delta=0; structure MAD 0.00303045
    - `deskew_cw_1deg`: measured **−1.0742°** (error 0.0742°);
      corner fill black delta=0; structure MAD 0.00303949
    - `deskew_ccw_2deg`: measured **+2.0240°** (error 0.0240°);
      corner fill black delta=0; structure MAD 0.00298297
    - extra blue fill `c=0x0000FF`: four corners RGB (0,0,255)
      delta=0; same +1.0742° measurement
    - `report_only`: empty graph; full-frame MAD 0; pixel SHA
      identical to source
  - Independent sign probe (320×180 upper-left red blob,
    `a=PI*±10/180`): positive `a` moved the blob right/up
    (visual clockwise); negative `a` moved it left/down
    (visual counterclockwise). This agrees with the official
    E2E and with the planner's `ffmpeg_deg = -api_deg` lock.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `transpose` / canvas-expanding rotate /
  `social_fit` / freeze-hold stand-ins, no horizon / EXIF /
  gravity auto-detect, must-not-modify trees untouched, public
  87-task counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `32ee65ce4c7a203d3ff55856e9292e63410b2ec6`, unmodified, push
  URL DISABLED.
