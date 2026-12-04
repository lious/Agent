# ADR 0528 — Delivery-fillborders planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 32.02

## Context

Phase 32 is an inverse-telecine, delivery-fillborders, chroma-NR,
and de-emphasis suite. Editors need a Web-safe planner that, given
frame size / frame rate / duration plus caller-declared
left / right / top / bottom widths (or a catalogued apply preset
that may fill the documented fixture default of 8,8,8,8 when the
four sides are omitted), emits a deterministic FFmpeg 7.1.5
`fillborders` graph as a legal-delivery path, without substituting
`crop` / `letterbox_crop`, `delogo`, `pad`, privacy `boxblur` /
`geq`, solid `drawbox`, or `cover_rect`, and without sharing
`deliveryDelogo*` / `letterboxCrop*` / `privacyBlur*` keys. The
work belongs in
`packages/studio_interchange/lib/src/delivery_fillborders/`.
`archive/`, `deliverable_matrix/`, `export_budget/`,
`formats/`, `keymap/`, `letterbox_crop/`, `master_qc/`,
`model/`, `privacy_blur/`, `render/`, `review/`,
`roundtrip/`, `delivery_watermark/`, `delivery_orientation/`,
`delivery_flip/`, `delivery_photosensitivity/`, and
`delivery_delogo/` were left untouched. Isolated replay kept dest
barrel order (ending in `delivery_delogo` after 31.02) and only
appended
`export 'src/delivery_fillborders/delivery_fillborders.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 32.05). Dest HEAD still matched the clone's unique
parent `c129671da1fcfbdbcb7d4c11ee90603dcc206de0` (Phase 32
plan); file contents were copied onto the current tip rather than
fast-forwarding or cherry-picking the clone SHA.

This path was deferred in Phase 31 only because it was not that
suite's main line. Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`)
probes in the Phase 32 plan locked the identity trap and the
keep-size contrast: bare / all-zero `fillborders` is bit-exact
identity with the source, so `report_only` and empty specs must
emit an empty graph and must not treat that default as "already
filled." `left+right > width` or `top+bottom > height` fails
filter init; `left+right == width` (or the height equivalent)
initializes but leaves no interior, so the planner rejects
`>= width` / `>= height` as `invalidFillbordersSpec`. `crop`
shrinks the frame and is not a substitute. E2E fill width must
fully cover the dirty edge, or smear / mirror only resample the
dirty pixels and look like a no-op.

## Decision

1. **`DeliveryFillbordersPlanner`** accepts a request (or a
   catalog preset) and compiles a `DeliveryFillbordersPlan`
   (schema `studio.deliveryFillborders.v1`). The planner does not
   spawn FFmpeg, does not invent dirty-edge detection, does not
   read the clock, and does not use a RNG. Compiled `fillborders`
   keys are always written in long-name order `left`, then
   `right`, then `top`, then `bottom`, then `mode`, and
   `color` is written explicitly on the fixed-black preset.
   Apply / export graphs are labelled `[0:v]…[vout]` and append
   `format=yuv420p`. The planner never emits `enable=`, never
   emits a bare `fillborders` as an applied graph, and does not
   include `wrap` / `fade` / `reflect` / `margins`. Legal sides
   are echoed as given and are not clamped into frame. All-zero
   sides, missing fields, or a partial border yield
   `insufficientFillbordersSpec` and an empty graph, `ok=false`.
   Negative sides, or `left+right >= width` /
   `top+bottom >= height`, yield `invalidFillbordersSpec` and an
   empty graph, `ok=false`. Non-finite side values cannot be
   stored as `int` and are rejected at the constructor / JSON
   layer with `ArgumentError`, not that issue code.
   `report_only` with a legal border echoes the four sides and
   frame size, emits an empty graph, stays `ok=true`, and never
   invents fixture widths or a fill mode.

2. **Four catalogued presets**, documented on a 320×180
   fixture with legal sides `8,8,8,8`. Apply presets that omit
   the four fields may use that same documented fixture default
   (companion code `fillbordersFromPresetDefaults`);
   `report_only` never does:

   - `fill_smear` —
     `[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,format=yuv420p[vout]`
   - `fill_mirror` —
     `[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=mirror,format=yuv420p[vout]`
   - `fill_fixed_black` —
     `[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=fixed:color=black,format=yuv420p[vout]`
   - `report_only` — empty filter graph; with a legal border,
     echoes `8,8,8,8` and 320×180

   An optional request `modeId` may override the catalog mode
   and accepts only `smear` / `mirror` / `fixed`. Other
   documented defaults taken from the sibling delivery planners
   and recorded here: `deliveryFillbordersMaxDimension=65535`,
   `deliveryFillbordersMaxFps=240.0`, duration stored in
   milliseconds, output `yuv420p`. State keys stay isolated
   from `deliveryDelogo*` / `letterboxCrop*` / `privacyBlur*`.

3. **`studio_interchange.dart`** on dest keeps the existing
   order and appends only
   `export 'src/delivery_fillborders/delivery_fillborders.dart';`
   after `delivery_delogo`. This module only **plans a
   caller-sided `fillborders` for legal delivery**; it does not
   replace letterbox crop, delivery delogo, privacy blur,
   watermark, orientation, or photosensitivity.

4. **`tools/local_render_ai/delivery_fillborders_e2e.sh`**
   (mode `100755`) synthesizes a 320×180 / 24 fps / 2.000 s
   (48 frames) flat RGB 64,64,64 plate (interior Y=71) with an
   opaque 8 px red border (source top-edge Y=81), compiles the
   catalog and empty / invalid-spec graphs without launching
   FFmpeg from the planner, applies the graphs with
   `/usr/bin/ffmpeg` 7.1.5 as raw `yuv420p` plus lossless ffv1,
   and measures interior / edge Y, leftover red edge pixels,
   duration, frame size, and pixel SHA. Temporary media lives
   under a unique `mktemp` directory
   `/tmp/studio_delivery_fillborders_e2e.XXXXXX` and is removed
   on exit. The official script was not modified for this
   replay (it already allocates a unique workdir).

## Consequences

- New `lib/src/delivery_fillborders/` sources and
  `test/delivery_fillborders_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p32-delivery-fillborders` @
  `9f08e9c2f414a51f208b8d0e358aaa75db2b12e4` onto dest HEAD
  `c129671da1fcfbdbcb7d4c11ee90603dcc206de0` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **321**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **346/346**
    (live dest baseline 321 + **25** in
    `delivery_fillborders_test.dart`)
  - `bash tools/local_render_ai/delivery_fillborders_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Helpers used `python3` and Dart 3.14.0. Workdir
    `/tmp/studio_delivery_fillborders_e2e.ZcDprC` (unique
    `mktemp`, cleaned on exit). Raw `yuv420p` source SHA
    `c974c65f21c86b98e61e6d2b76442e449f012534f2fd3aaa650157644aab24d7`.
    Size 320×180, 48 frames, duration 2.000000 s on every
    path. Interior Y on the source is 71; source top / border
    edge Y is 81; the 8 px dirty red edge is fully covered by
    the fill width. No path used `crop` to shrink the frame.
    - `fill_smear` / `fill_mirror`: interior
      (8,8)–(312,172) Y min/max/mean=71; all four edges
      Y=71 (top 81→71); leftover red edge pixels 0; output
      SHA both
      `37e764183056b011fab5b9708888f41724a6a8ec7fc0f836b0c20ac6d985e5a1`
      (identical pixels on a flat gray plate after smear or
      mirror is expected). Duration and size held. Graphs are
      real `fillborders`, not crop or delogo.
    - `fill_fixed_black`: interior Y=71; all four edges
      Y=16; leftover red edge pixels 0; output SHA
      `1a3704bebc6bd47049e833776943828da187ece4485ac26d0a3275e81546c9d9`.
    - `report_only`, `empty_spec`, and `invalid_spec`
      (overflow, `left+right >= width`): empty graphs,
      `copy_source`, SHA identical to the source, red edge
      still present, not rendered as a filled deliverable.
      `empty_spec` / `invalid_spec` are `ok=false`.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `crop` / `letterbox_crop` / `delogo` / `pad` /
  privacy `boxblur` / `geq` / solid `drawbox` / `cover_rect`
  stand-ins, no `enable=`, no bare `fillborders` as an applied
  graph, all-zero / missing specs are
  `insufficientFillbordersSpec` with an empty graph,
  `deliveryDelogo*` / `letterboxCrop*` / `privacyBlur*` keys
  isolated, must-not-modify trees including `delivery_delogo/`
  and `letterbox_crop/` untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `9f08e9c2f414a51f208b8d0e358aaa75db2b12e4`, unmodified,
  push URL DISABLED. No other Phase 32 increments were
  replayed in this commit, and 32.05 workbench assembly was
  not started. ADR numbers 0527, 0529, 0530, and 0531 remain
  reserved and unwritten.
