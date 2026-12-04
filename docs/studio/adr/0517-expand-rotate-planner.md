# ADR 0517 — AABB expand-rotate planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 30.01

## Context

Phase 30 is an expand-rotate, photosensitivity, deblock, and
hiss-cleanup suite. Editors need a Web-safe planner that, given
frame size / frame rate / duration plus a caller-declared angle
in degrees, emits a deterministic FFmpeg 7.1.5 `rotate` graph
whose output canvas is the even axis-aligned bounding box of
the rotated frame, without inventing horizon / EXIF / gravity
detection, and without substituting keep-size deskew
(`deskew_rotate`, `ow=iw:oh=ih`), 90°-class
`delivery_orientation` (`transpose`), or delivery flip
(`hflip` / `vflip`). Phase 29.01 already locked the same
`rotate` sign convention in ADR 0512: the caller-facing API
treats a positive angle as visual counterclockwise, while this
machine's FFmpeg 7.1.5-0+deb13u1 treats a positive `a` as
visual clockwise, so compiled graphs must use
`ffmpeg_deg = -api_deg` and the spelling `a=PI*<ffmpeg_deg>/180`.
This increment must not “correct” tests back to the stale
Phase 29 plan prose that claimed a positive `a` was
counterclockwise. Local 7.1.5 also rejects `rotw(a)` / `roth(a)`
(`invalid expression 'roth(a)'`), so `ow` / `oh` must be
planner-computed even decimal integer literals, never `rotw`,
`roth`, `hypot`, or `iw` / `ih` expressions. Angles are accepted
only when finite and non-zero inside the open interval
`(-90, 90)` degrees. A 0° request yields an empty graph plus
`zero_angle_empty` (`ok=true`) and must never emit
`rotate=a=0`. An absolute angle of 90° or more, or a
non-finite angle, yields an empty graph plus
`right_angle_use_orientation_or_flip` and must not be clamped
to 89° or turned into a swapped 360×640 / evenCeil-lifted
362×640 frame. The work belongs in
`packages/studio_motion_fx/lib/src/expand_rotate/`.
`social_fit/`, `deinterlace/`, `edit_transitions/`,
`stabilization/`, `auto_reframe.dart`, `platform_safe_zone.dart`,
`delivery/`, `caption_burnin/`, `delivery_bumpers/`,
`chroma_key/`, `titles/`, `thumbnail/`, `masking/`, `matting/`,
`bookend_fade/`, `freeze_hold/`, `deskew_rotate/`,
`studio_prefab_assets`, and `studio_interchange`
`delivery_orientation/` / `delivery_flip/` were left untouched.
Isolated replay kept dest barrel order (ending in
`deskew_rotate` after 29.01) and only appended
`export 'src/expand_rotate/expand_rotate.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for 30.05). Dest had already
moved past the clone's unique parent
`b527646ae13d4deae076101f1744f2efe8002fbb` through 30.04 /
ADR 0520 (`466d82a761fb8ff70e14ac883bb874903a86baf6`), so file
contents were copied onto the current tip rather than
fast-forwarding the clone SHA.

## Decision

1. **`ExpandRotatePlanner`** accepts an `ExpandRotateRequest`
   (preset, frame size, duration, frame rate, optional
   caller-declared angle in degrees, optional fill color,
   optional bilinear flag) and compiles an `ExpandRotatePlan`.
   The planner does not spawn FFmpeg, does not invent horizon
   or EXIF/gravity detection, does not read the clock, and
   does not use a RNG. Caller-facing angles follow ADR 0512:
   positive = visual counterclockwise. Compiled `a=` uses only
   `PI*<ffmpeg_deg>/180` with `ffmpeg_deg = -api_deg` (a +30°
   CCW expand-rotate emits `a=PI*-30/180`; a −30° CW
   expand-rotate emits `a=PI*30/180`). Parameter order is
   locked as `a:ow:oh:c:bilinear`. The export graph appends
   `format=yuv420p`. `ow` / `oh` are even decimal integer
   literals from the AABB

   `ow = evenCeil(iw*|cos θ| + ih*|sin θ|)`,
   `oh = evenCeil(iw*|sin θ| + ih*|cos θ|)`,

   where `θ` is the absolute angle in radians and `evenCeil`
   ceils first, then adds 1 when the result is odd. For a
   640×360 source this yields ±15° → 712×514, ±30° → 736×632,
   ±45° → 708×708. Duration and frame rate are unchanged;
   output size is typically larger than the source. Default
   fill is black. `report_only` emits an empty graph
   (`report_only_empty`), keeps source pixels, and may echo a
   valid planned box for inspection. A 0° apply request emits
   an empty graph and `zero_angle_empty` (`ok=true`).
   `|angle| ≥ 90°` or a non-finite angle emits an empty graph,
   `ok=false`, error `rightAngleUseOrientationOrFlip` (wire
   `right_angle_use_orientation_or_flip`), and planned size
   equal to the source; it is never clamped to 89°. The
   Dart export name `expandRotateReportOnlyId` is used so it
   does not collide with `deskewRotateReportOnlyId`; the wire
   id remains `report_only`.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=rotate` (`angle`/`a` radian string,
   default `0`; `out_w`/`ow`, `out_h`/`oh`, default `iw` /
   `ih`; `fillcolor`/`c`, default `black`; `bilinear`,
   default true). Live 7.1.5 does not accept `rotw` / `roth`.
   The planner never emits those expressions, never emits
   `ow=iw` / `oh=ih`, never emits `transpose` / `hflip` /
   `vflip` / `setpts` / `atempo`, and never writes timeline
   `enable=` expressions. Locked applying-graph shape:

   `rotate=a=PI*<ffmpeg_deg>/180:ow=<even>:oh=<even>:c=<fill>:bilinear=<0|1>,format=yuv420p`

   - `expand_ccw_30deg` — API +30°,
     `rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1,format=yuv420p`
     on a 640×360 source
   - `expand_cw_30deg` — API −30°,
     `rotate=a=PI*30/180:ow=736:oh=632:c=black:bilinear=1,format=yuv420p`
     (same box, opposite sign)
   - `expand_ccw_45deg` — API +45°,
     `rotate=a=PI*-45/180:ow=708:oh=708:c=black:bilinear=1,format=yuv420p`
     on a 640×360 source
   - `report_only` — empty filter graph + warning
     `report_only_empty`

3. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only
   `export 'src/expand_rotate/expand_rotate.dart';` after
   `deskew_rotate`. This module only **plans a caller-declared
   canvas-expanding rotate**; it does not replace
   `deskew_rotate`, delivery orientation, or delivery flip.

4. **`tools/local_render_ai/expand_rotate_e2e.sh`** (mode
   `100755`) compiles the four presets plus a 0° override and
   a 90° rejection, synthesizes a 640×360 / 30 fps / 2.000 s
   plate with an asymmetric red L, a green mark, and a moving
   top tick (so first and last frames differ), renders the
   three applying graphs with real FFmpeg 7.1.5, and measures
   output size, duration, corner fill, marker-in-frame, and
   signed visual angle (API positive = CCW). Temporary media
   lives under a `mktemp` directory
   `/tmp/studio_expand_rotate_e2e.XXXXXX` and is removed on
   exit. The official script was not modified for this replay.

## Consequences

- New `lib/src/expand_rotate/` sources and
  `test/expand_rotate_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p30-expand-rotate` @
  `11b1f911c7d1e48930bf0ab50cfc8e22af534a49` onto dest HEAD
  `466d82a761fb8ff70e14ac883bb874903a86baf6` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **430**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **464/464**
    (live dest baseline 430 + **34/34** in
    `expand_rotate_test.dart`)
  - `bash tools/local_render_ai/expand_rotate_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. Source
    plate 640×360 / 30 fps / 2.000000 s / 60 frames,
    RGB SHA
    `7981381c85c1197a2c553456ec28261083f349d3b6206b381a7661139e7a97e1`
    (first and last frame SHAs differ). All applying outputs
    keep duration 2.000000 s (error 0). Corner fill delta 0
    on the three applying presets (black). Markers stayed
    in frame.
    - `expand_ccw_30deg`: 736×632,
      `rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1,format=yuv420p`,
      measured **29.998056°** (error −0.001944°, API
      positive = visual CCW)
    - `expand_cw_30deg`: 736×632,
      `rotate=a=PI*30/180:ow=736:oh=632:c=black:bilinear=1,format=yuv420p`,
      measured **−29.998056°** (error +0.001944°, opposite
      orientation)
    - `expand_ccw_45deg`: 708×708,
      `rotate=a=PI*-45/180:ow=708:oh=708:c=black:bilinear=1,format=yuv420p`,
      measured **45.000000°** (error 0)
    - `report_only`: 640×360, empty graph +
      `report_only_empty`; pixel SHA identical to the source
      (`7981381c85c1197a2c553456ec28261083f349d3b6206b381a7661139e7a97e1`)
    - 0° override of `expand_ccw_30deg`: empty graph +
      `zero_angle_empty` (`ok=true`), planned size still
      640×360, no rotated film rendered
    - 90° override: empty graph +
      `rightAngleUseOrientationOrFlip` (`ok=false`), planned
      size still 640×360, not clamped to 89°, no swapped
      frame rendered
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest
    tools/tests/test_s10_*guardrail*.py -q`: **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `rotw` / `roth` / `hypot` / `ow=iw` / `oh=ih`,
  no `transpose` / `hflip` / `vflip` stand-ins, sign lock
  matches ADR 0512, must-not-modify trees including
  `deskew_rotate/` untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `11b1f911c7d1e48930bf0ab50cfc8e22af534a49`, unmodified, push
  URL DISABLED. No other Phase 30 increments were replayed in
  this commit.
