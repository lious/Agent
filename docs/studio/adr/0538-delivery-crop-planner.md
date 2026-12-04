# ADR 0538 — Delivery-crop planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 34.02

## Context

Phase 34 is a directional-blur, delivery-crop, exposure-
compensation, and dynamic-audio-normalization suite. Editors
need a Web-safe planner that, given a caller-declared even
target width and height plus an optional origin (or a
catalogued crop preset), emits a deterministic FFmpeg
7.1.5 `crop=W:H:X:Y` graph that *crops* the frame to that
window, without inventing a target, without auto-fitting a
delivery platform, and without substituting `scale` /
`delivery_scale` (which stretches), `pad` / `social_fit`
(which adds borders), or `letterbox_crop` (which detects
known bars). The work belongs in
`packages/studio_interchange/lib/src/delivery_crop/`.
`archive/`, `deliverable_matrix/`, `export_budget/`,
`formats/`, `keymap/`, `letterbox_crop/`, `master_qc/`,
`model/`, `privacy_blur/`, `render/` (including
`ai_pipeline_render_compiler.dart`), `review/`,
`roundtrip/`, `delivery_watermark/`,
`delivery_orientation/`, `delivery_flip/`,
`delivery_photosensitivity/`, `delivery_delogo/`,
`delivery_fillborders/`, and `delivery_scale/` were left
untouched. Isolated replay kept dest barrel order (ending
in `delivery_scale` after 33.02) and only appended
`export 'src/delivery_crop/delivery_crop.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 34.05). Dest had already moved
through 34.03 / ADR 0539 and 34.01 / ADR 0537 to
`015a0d02248636256e0ef4a72999900a8099bda5` since the
clone's unique parent
`500977cb5ce2f5db297a8530e268b92b1550674e` (Phase 34
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `cba67041d7e31a73b1f1dc27987e1843a5b48c53`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) has traps
that this increment must not treat as a pass:

- Bare `crop` and same-size `crop=320:180` are bit-exact
  identity with the 320×180 source (SHA
  `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`).
  Those graphs must never be emitted as a successful
  applied path and must never be used as `report_only`.
- Applied graphs must always write integer-literal
  `crop=W:H:X:Y`. When the origin is omitted, the planner
  first computes a centered integer origin (on 320×180, a
  160×90 window is `x=80,y=45`). An omitted-origin
  `crop=160:90` has the same pixel SHA as the locked
  center graph, so pixel SHA alone cannot prove `80:45`
  was written.
- Odd `crop=161:91` silently evens to 160×90 on this
  binary and shares the centered SHA
  `a4f33bfe03eff75131df9ea5f05b11784db55c48b120111f6f275bead4d3a4e1`
  (1036800 bytes). The planner must reject odd width or
  height itself as `invalidCropSpec` and an empty graph.
  That SHA must never count as proof of an odd-sized
  output. Odd *origins* are legal (the locked center graph
  includes `y=45`).
- Oversized `crop=640:360` on a 320×180 source fails
  filter init (FFmpeg error −22, process exit 234). The
  planner must reject out-of-bounds windows itself and
  must not clamp. This failure is not a pass.
- This increment does **not** write `setsar`. Applied
  output SAR / DAR may be N/A on remuxed raw/ffv1, which
  is expected.

A missing width or height, only one side given, or an
origin given on only one axis yields
`insufficientCropSpec` and an empty graph; a partial
caller target is not mixed with preset defaults, and a
centered target is not invented. Non-positive,
non-integer, odd width/height, or out-of-bounds
(`w>srcW` / `h>srcH` / `x+w>srcW` / `y+h>srcH`) yields
`invalidCropSpec` and an empty graph; values are not
clamped. `report_only` is an empty graph that echoes a
declared even W/H/X/Y plus the source frame size, and
does not invent a target. Workbench default suggestion
is `DeliveryCropPreset.workbenchDefault` → `crop_160x90`.
`scale=160:90:flags=lanczos,setsar=1,format=yuv420p` (SHA
`89e529b458abb23672628a8363904715fdb95044b65133257936c4fa8c026f80`)
and pad / letterbox_crop / social_fit must not count as a
pass.

## Decision

1. **`DeliveryCropPlanner`** accepts a request (or
   `planPreset`) and compiles a `DeliveryCropPlan`
   (schema `studio.deliveryCrop.v1`). The planner does
   not spawn FFmpeg, does not invent a target size, does
   not auto-fit a platform, does not read the clock, and
   does not use a RNG. Catalog applied graphs always write
   integer-literal `crop=W:H:X:Y`, append
   `format=yuv420p`, include `[0:v]` / `[vout]`, and never
   emit `enable=`, `keep_aspect=1`, expressions such as
   `iw` / `ih` / `(in_w-out_w)/2`, `setsar`, a bare
   `crop`, or `crop=W:H` without `X:Y`. A missing or
   one-sided target or origin yields
   `insufficientCropSpec` and an empty graph. An odd,
   non-positive, non-integer, or out-of-bounds window
   yields `invalidCropSpec` and an empty graph; values are
   not clamped. Isolated workbench / state-key prefixes
   reserved for later assembly are `deliveryCrop*` /
   `p34-crop-*`, never `deliveryScale*` / `p33-scale-*` /
   `deliveryFillborders*` / `p32-fillborders-*` /
   `letterboxCrop*` / `socialFit*` /
   `deliveryOrientation*` / `deliveryFlip*` /
   `deliveryDelogo*` / `privacyBlur*`.

2. **Three catalogued presets.** Locked applied graphs
   (source 320×180):

   - `crop_160x90` —
     `[0:v]crop=160:90:80:45,format=yuv420p[vout]`
   - `crop_160x90_topleft` —
     `[0:v]crop=160:90:0:0,format=yuv420p[vout]`
   - `report_only` — empty filter graph; echoes a declared
     even W/H/X/Y plus the source frame size; does not
     invent a target or change frames

   Workbench default suggestion:
   `DeliveryCropPreset.workbenchDefault` → `crop_160x90`.

3. **`studio_interchange.dart`** on dest keeps the existing
   order and appends only
   `export 'src/delivery_crop/delivery_crop.dart';`
   after `delivery_scale`. This module only **plans a
   caller-declared delivery crop**; it does not replace
   `delivery_scale`, `letterbox_crop`,
   `delivery_fillborders`, social-fit padding, or the AI
   render compiler.

4. **`tools/local_render_ai/delivery_crop_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000000 s (48 frames) as raw
   `yuv420p`, compiles the catalog graphs without
   launching FFmpeg from the planner, applies the graphs
   with `/usr/bin/ffmpeg` 7.1.5, and measures raw
   full-frame SHA plus geometry (not decoder-expanded
   RGB). A bare `crop`, same-size `crop=320:180`, an
   omitted-origin `crop=160:90`, a local `crop=161:91`,
   a same-target `scale=160:90:flags=lanczos,setsar=1,format=yuv420p`,
   and an oversized `crop=640:360` are recorded as
   contrasts, not a pass. Temporary media lives under a
   unique `mktemp` directory
   `/tmp/studio_p34_delivery_crop_e2e.XXXXXX` (or under
   `STUDIO_P34_DELIVERY_CROP_E2E_DIR` when set) and is
   removed on exit. The official script was not modified
   for this replay.

## Consequences

- New `lib/src/delivery_crop/` sources and
  `test/delivery_crop_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire delivery crop into the
  default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p34-delivery-crop` @
  `cba67041d7e31a73b1f1dc27987e1843a5b48c53` onto dest HEAD
  `015a0d02248636256e0ef4a72999900a8099bda5` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test
  count before replay was **372**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **403/403**
    (live dest baseline 372 + **31/31** in
    `delivery_crop_test.dart`)
  - `bash tools/local_render_ai/delivery_crop_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script not
    modified. Helpers used `python3`. Workdir
    `/tmp/studio_p34_delivery_crop_e2e.Q7the2` (unique
    `mktemp`, cleaned on exit). Measurements are on raw
    `yuv420p`. Duration 2.000000 s and 48 frames / 24 fps
    on every applied and copy_source path (0.000 s slop).
    - Source full-frame SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`
      (4147200 bytes); remuxed raw/ffv1 SAR / DAR N/A.
    - `crop_160x90`: graph
      `[0:v]crop=160:90:80:45,format=yuv420p[vout]` (not
      `crop=160:90`); 160×90 / 48 frames / 2.000000 s;
      SHA
      `a4f33bfe03eff75131df9ea5f05b11784db55c48b120111f6f275bead4d3a4e1`
      (1036800 bytes); output SAR / DAR N/A (no
      `setsar`).
    - `crop_160x90_topleft`: graph
      `[0:v]crop=160:90:0:0,format=yuv420p[vout]`; SHA
      `8bf42a57fee1d394fe0f78fd27a1a638360a3214a85bf517eb42cb9e149dd3d9`
      (1036800 bytes), distinct from the center crop.
    - `report_only`, empty spec, and odd spec: empty
      graph; full-frame SHA identical to the source
      (copy_source), keep 320×180 / 48 frames / 4147200
      bytes, not written as already cropped. Empty →
      `insufficientCropSpec`; odd width/height →
      `invalidCropSpec`.
    - Bare `crop` and same-size `crop=320:180` contrast
      (not emitted, not a pass): both SHA equal the
      source (identity).
    - Omitted-origin `crop=160:90` contrast: pixel SHA
      equals the locked center graph, but the applied
      catalog graph still writes `80:45`.
    - Local `crop=161:91` contrast (not a pass): silently
      evens to 160×90, 1036800 bytes, SHA equals the
      centered crop. The planner `odd_spec` path stayed
      copy_source and did not treat that SHA as an odd
      output.
    - Same-target
      `scale=160:90:flags=lanczos,setsar=1,format=yuv420p`
      contrast (not a pass): SHA
      `89e529b458abb23672628a8363904715fdb95044b65133257936c4fa8c026f80`
      ≠ center crop.
    - Oversized `crop=640:360` contrast (not a pass):
      filter init failed with FFmpeg error −22, process
      exit 234.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `scale` / `pad` / `letterbox_crop` /
  `social_fit` implementation or E2E stand-in, no
  `enable=`, no `iw` / `ih` / `(in_w-out_w)/2`
  expressions, no `keep_aspect=1`, no `setsar`, no bare
  `crop` or `crop=W:H` as an applied graph, no reused
  `deliveryScale*` / `p33-scale-*` / `letterboxCrop*` /
  `deliveryFillborders*` error codes or state keys, no
  invented target, `report_only` / missing / odd /
  invalid are empty graphs, catalog graphs lock
  `crop=W:H:X:Y` with trailing `format=yuv420p`,
  must-not-modify trees including `delivery_scale/`,
  `delivery_fillborders/`, `letterbox_crop/`, and
  `ai_pipeline_render_compiler` untouched, public
  87-task counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `cba67041d7e31a73b1f1dc27987e1843a5b48c53`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p34-dblur`,
  `/workspace/studio-p34-dynaudnorm`, and
  `/workspace/studio-p34-exposure` were left untouched.
  No other Phase 34 increments were replayed in this
  commit, and 34.04 / 34.05 were not started. This
  commit writes only ADR 0538. ADR 0537 and 0539 already
  exist. ADR numbers 0540 and 0541 remain reserved and
  unwritten.
