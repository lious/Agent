# ADR 0523 — Delivery-delogo planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 31.02

## Context

Phase 31 is a keystone, delivery-delogo, colorspace-matrix, and
mains-hum suite. Editors need a Web-safe planner that, given
frame size / frame rate / duration plus a caller-declared logo
rectangle (or a catalogued apply preset that may fill the
documented fixture default when the four fields are omitted),
emits a deterministic FFmpeg 7.1.5 `delogo` graph as a
legal-delivery path, without substituting `cover_rect`,
privacy `boxblur` / `geq`, solid `drawbox`, or `fillborders`,
and without sharing `privacyBlur*` keys. The work belongs in
`packages/studio_interchange/lib/src/delivery_delogo/`.
`archive/`, `deliverable_matrix/`, `export_budget/`,
`formats/`, `keymap/`, `letterbox_crop/`, `master_qc/`,
`model/`, `privacy_blur/`, `render/`, `review/`,
`roundtrip/`, `delivery_watermark/`, `delivery_orientation/`,
`delivery_flip/`, and `delivery_photosensitivity/` were left
untouched. Isolated replay kept dest barrel order (ending in
`delivery_photosensitivity` after 30.02) and only appended
`export 'src/delivery_delogo/delivery_delogo.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 31.05). Dest had already moved to
`e9a07e9c656445dbed48da2c5522fba30ad4e356` (31.01 / ADR 0522,
itself after 31.03 / ADR 0524) since the clone's unique parent
`057ead22fbc9ba575885059d1ee98556243f04c2` (Phase 31 plan);
file contents were copied onto the current tip rather than
fast-forwarding the clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) fails
`delogo` init if `x` is missing or `x=-1` (`Option x was not
set`). The planner must catch a missing or illegal rectangle
before emitting, and must never hand `x=-1` to FFmpeg. A
`show=1` overlay would reveal the search rectangle on the
deliverable and is forbidden. `report_only` must be an empty
graph; a missing or invalid rect must not pass the source
through as if delogo were already applied.

## Decision

1. **`DeliveryDelogoPlanner`** accepts a request (or a
   catalog preset) and compiles a `DeliveryDelogoPlan`
   (schema `studio.deliveryDelogo.v1`). The planner does not
   spawn FFmpeg, does not invent a logo location, does not
   read the clock, and does not use a RNG. Compiled `delogo`
   keys are always written in long-name order `x`, then `y`,
   then `w`, then `h`. Apply / export graphs are labelled
   `[0:v]…[vout]` and append `format=yuv420p`. The planner
   never emits `show=1`, `enable=`, or `x=-1`. A missing or
   invalid rectangle (missing fields, negative, zero size,
   out of frame, or `x=-1`) yields `insufficientDelogoSpec`
   and an empty graph, `ok=false`. `report_only` with a legal
   rectangle echoes the (clamped) rect and frame size, emits
   an empty graph, and stays `ok=true`. `report_only` without
   a legal rectangle is also `insufficientDelogoSpec` and an
   empty graph; it must not invent a fixture rect.

2. **Four catalogued presets**, documented on a 320×180
   fixture with legal rect `20,20,40,24`. Apply presets that
   omit the four fields may use that same documented fixture
   default; `report_only` never does. Pad expands an
   already-legal source rect by 2 or 4 px on each side, then
   clamps to the frame. Out-of-bounds after expand is
   clamped, not rejected (example: `(0,0,40,24)` + pad 2 →
   `(0,0,42,26)`):

   - `delogo_exact` —
     `[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]`
   - `delogo_padded_2` —
     `[0:v]delogo=x=18:y=18:w=44:h=28,format=yuv420p[vout]`
   - `delogo_padded_4` —
     `[0:v]delogo=x=16:y=16:w=48:h=32,format=yuv420p[vout]`
   - `report_only` — empty filter graph; with a legal rect,
     echoes `20,20,40,24` and 320×180

   Companion issue codes include `delogoFromPresetDefaults`,
   `delogoRectanglePadded`, and `delogoRectangleClamped`.
   State keys stay isolated from `privacyBlur*`.

3. **`studio_interchange.dart`** on dest keeps the existing
   order and appends only
   `export 'src/delivery_delogo/delivery_delogo.dart';`
   after `delivery_photosensitivity`. This module only
   **plans a caller-rect `delogo` for legal delivery**; it
   does not replace privacy blur, letterbox crop, watermark,
   orientation, or photosensitivity.

4. **`tools/local_render_ai/delivery_delogo_e2e.sh`**
   (mode `100755`) synthesizes a 320×180 / 24 fps / 2.000 s
   (48 frames) flat RGB 64,64,64 plate with an opaque red
   logo at `(20,20)` 40×24, compiles the catalog and
   empty / invalid-spec graphs without launching FFmpeg from
   the planner, applies the graphs with `/usr/bin/ffmpeg`
   7.1.5 as raw `yuv420p` plus lossless ffv1, and measures
   interior mean RGB, leftover logo pixels, exterior max Δ,
   duration, frame size, and pixel SHA. Temporary media lives
   under a unique `mktemp` directory
   `/tmp/studio_delivery_delogo_e2e.XXXXXX` and is removed on
   exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/delivery_delogo/` sources and
  `test/delivery_delogo_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p31-delivery-delogo` @
  `0005ce89f0f75e79cad84c34c59d9ba773891877` onto dest HEAD
  `e9a07e9c656445dbed48da2c5522fba30ad4e356` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **301**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **321/321**
    (live dest baseline 301 + **20/20** in
    `delivery_delogo_test.dart`)
  - `bash tools/local_render_ai/delivery_delogo_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Helpers used `python3`. Workdir
    `/tmp/studio_delivery_delogo_e2e.IPiYOd` (unique
    `mktemp`, cleaned on exit). Raw `yuv420p` source SHA
    `bfee24e0987183c04c1bc1819b5d680d2aabb1740b737cf9a661dfc84f1834d7`.
    Size 320×180, 48 frames, duration 2.000000 s on every
    path. After yuv420p round-trip the logo color is RGB
    **253,0,0** (lavfi `0xFF0000`, not 255,0,0); background
    stays 64,64,64.
    - `delogo_exact` / `delogo_padded_2` /
      `delogo_padded_4`: applied rects `20,20,40,24` <
      `18,18,44,28` < `16,16,48,32`; interior mean RGB
      **64.0000,64.0000,64.0000**, leftover logo pixels 0,
      exterior max Δ=0; output SHA all
      `37e764183056b011fab5b9708888f41724a6a8ec7fc0f836b0c20ac6d985e5a1`
      (identical pixels on a flat plate is expected; pad is
      proven by the emitted rectangles). Duration and size
      held. Not accepted as a blur-cover pass: the graphs
      are real `delogo`.
    - `report_only`, `empty_spec`, and `invalid_spec`
      (`x=-1`): empty graphs, `copy_source`, SHA identical
      to the source, logo still present, not rendered as a
      delogoed deliverable. `empty_spec` / `invalid_spec`
      are `ok=false`; `x=-1` is never handed to FFmpeg.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `cover_rect` / privacy `boxblur` / `geq` /
  solid `drawbox` / `fillborders` stand-ins, no `show=1` or
  `enable=`, no `x=-1` handed to FFmpeg, `privacyBlur*` keys
  isolated, must-not-modify trees including `privacy_blur/`
  and `delivery_photosensitivity/` untouched, public 87-task
  counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `0005ce89f0f75e79cad84c34c59d9ba773891877`, unmodified,
  push URL DISABLED. No other Phase 31 increments were
  replayed in this commit, and 31.05 workbench assembly was
  not started. ADR numbers 0525 and 0526 remain reserved
  and unwritten.
