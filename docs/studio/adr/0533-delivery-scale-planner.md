# ADR 0533 — Delivery-scale planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 33.02

## Context

Phase 33 is a shear, delivery-scale, chroma-shift, and
stereo-width suite. Editors need a Web-safe planner that,
given a caller-declared even target width and height (or a
catalogued stretch preset), emits a deterministic FFmpeg
7.1.5 `scale` + `setsar=1` graph that *stretches* the frame
to that size, without inventing a target, without auto-
fitting a delivery platform, and without substituting
`crop` / `letterbox_crop` (which shrinks the frame),
`pad` / `social_fit` (which adds borders), or
`zoompan`. The work belongs in
`packages/studio_interchange/lib/src/delivery_scale/`.
`archive/`, `deliverable_matrix/`, `export_budget/`,
`formats/`, `keymap/`, `letterbox_crop/`, `master_qc/`,
`model/`, `privacy_blur/`, `render/` (including
`ai_pipeline_render_compiler.dart`), `review/`,
`roundtrip/`, `delivery_watermark/`,
`delivery_orientation/`, `delivery_flip/`,
`delivery_photosensitivity/`, `delivery_delogo/`, and
`delivery_fillborders/` were left untouched. Isolated
replay kept dest barrel order (ending in
`delivery_fillborders` after 32.02) and only appended
`export 'src/delivery_scale/delivery_scale.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 33.05). Dest had already moved
through 33.03 / ADR 0534 and 33.01 / ADR 0532 to
`6a659e06e6094f9c11f06e5457938b51f14936c3` since the
clone's unique parent
`e3f315f824cdf31b0072417a6bfade556b4f0b98` (Phase 33
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `cca0243a11ddfc84efc203d3563a4aa6b91a842e`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) has traps
that this increment must not treat as a pass:

- Same-size `scale=320:180:flags=lanczos` and a bare
  `scale` are bit-exact identity with the 320×180 source.
  Those graphs must never be emitted as a successful
  applied path and must never be used as `report_only`.
- `flags=` must always be written. On a 2× board,
  `lanczos`, `bilinear`, and `bicubic` produce three
  distinct pixel SHAs, so a bare `scale=W:H` must not
  pretend lanczos was used. Allowed flags are only
  `lanczos` / `bilinear` / `bicubic`; an unknown flag is
  rejected at request construction (`ArgumentError`),
  matching fillborders `modeId`.
- `setsar=1` does **not** change raw pixel SHA. A source
  tagged SAR 10:11, then scaled 2× with lanczos, keeps the
  same pixel SHA as the untagged 2× lanczos path, whether
  or not `setsar=1` is in the graph. Acceptance must also
  check SAR / DAR metadata (applied output is SAR 1:1 /
  DAR 16:9). Pixel SHA alone cannot prove `setsar` ran.
- This binary will successfully write odd-width yuv420p
  (for example `scale=1921:1080`). The planner must reject
  odd, non-positive, non-integer, or `> 65535` targets as
  `invalidScaleSpec` and an empty graph, without clamping
  and without relying on FFmpeg to refuse them.

A missing width or height, or only one side given, yields
`insufficientScaleSpec` and an empty graph; a partial
caller target is not mixed with preset defaults.
`report_only` is an empty graph that echoes a declared
even W/H (and optional flags) plus the source frame size,
and does not invent a target. Workbench default suggestion
is `DeliveryScalePreset.workbenchDefault` →
`scale_1920x1080`. The E2E apply fixture is
`scale_640x360` from the 320×180 board.

## Decision

1. **`DeliveryScalePlanner`** accepts a request (or
   `planPreset`) and compiles a `DeliveryScalePlan`
   (schema `studio.deliveryScale.v1`). The planner does
   not spawn FFmpeg, does not invent a target size, does
   not auto-fit a platform, does not read the clock, and
   does not use a RNG. Catalog applied graphs always write
   `flags=`, append `setsar=1` and `format=yuv420p`,
   include `[0:v]` / `[vout]`, and never emit `enable=`,
   `force_original_aspect_ratio`, `fps=`, `setpts`,
   `zoompan`, a bare `scale`, or `scale=W:H` without
   flags. Allowed flags are `lanczos` / `bilinear` /
   `bicubic`. A missing or one-sided target yields
   `insufficientScaleSpec` and an empty graph. An odd,
   non-positive, non-integer, or `> 65535` target yields
   `invalidScaleSpec` and an empty graph; values are not
   clamped. Isolated workbench / state-key prefixes
   reserved for later assembly are `deliveryScale*` /
   `p33-scale-*`, never `letterboxCrop*` /
   `deliveryFillborders*` / `p32-fillborders-*` /
   `socialFit*` / `deliveryOrientation*` /
   `deliveryFlip*`.

2. **Three catalogued presets.** Locked applied graphs:

   - `scale_640x360` —
     `[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]`
   - `scale_1920x1080` —
     `[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]`
   - `report_only` — empty filter graph; echoes a declared
     even W/H and optional flags plus the source frame
     size; does not invent a target or change frames

   Workbench default suggestion:
   `DeliveryScalePreset.workbenchDefault` →
   `scale_1920x1080`.

3. **`studio_interchange.dart`** on dest keeps the existing
   order and appends only
   `export 'src/delivery_scale/delivery_scale.dart';`
   after `delivery_fillborders`. This module only **plans
   a caller-declared delivery stretch**; it does not
   replace `letterbox_crop`, `delivery_fillborders`,
   social-fit padding, or the AI render compiler's
   existing `scale=W:H` fragments.

4. **`tools/local_render_ai/delivery_scale_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000000 s (48 frames) as raw
   `yuv420p`, compiles the catalog graphs without
   launching FFmpeg from the planner, applies the graphs
   with `/usr/bin/ffmpeg` 7.1.5, and measures raw pixels,
   frame count, duration, and SAR / DAR metadata. Same-
   size / bare-`scale` identity controls, a SAR 10:11
   source plus a no-`setsar` 2× lanczos path, and same-
   target `crop=640:360` / `pad=640:360` are recorded as
   contrasts, not a pass. Temporary media lives under a
   unique `mktemp` directory
   `/tmp/studio_delivery_scale_e2e.XXXXXX` and is removed
   on exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/delivery_scale/` sources and
  `test/delivery_scale_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire delivery scale into the
  default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p33-delivery-scale` @
  `cca0243a11ddfc84efc203d3563a4aa6b91a842e` onto dest
  HEAD `6a659e06e6094f9c11f06e5457938b51f14936c3` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test
  count before replay was **346**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **372/372**
    (live dest baseline 346 + **26/26** in
    `delivery_scale_test.dart`)
  - `bash tools/local_render_ai/delivery_scale_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script
    not modified. Helpers used `python3`. Workdir
    `/tmp/studio_delivery_scale_e2e.OMybbu` (unique
    `mktemp`, cleaned on exit). Every case held 24 fps /
    48 frames / duration 2.000000 s (0.000 s slop).
    - Source `testsrc2` 320×180 SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`
      (4147200 bytes). Remuxed raw ffv1 SAR is N/A.
    - `scale_640x360` lanczos: 640×360, SAR 1:1 / DAR
      16:9, SHA
      `7bf11c94ba22dd09cbb687665e829bd08438c888e81aaeb169e692f2d6a5ddb4`
      (16588800 bytes).
    - `scale_1920x1080` lanczos: 1920×1080, SAR 1:1 /
      DAR 16:9, SHA
      `90dbac557ba3b848aec459afe392df3bad1e13b7b8d5d01469f5630e74087fe4`.
    - 2× bilinear SHA
      `45f2280eb46af0a06025203de564ff8b04f019af6891eb197fcb70db5b26c097`;
      2× bicubic SHA
      `c27c8a69d0b829418946ef11f524c617b208b7009185d2caf6857d27263f16b9`
      (lanczos / bilinear / bicubic all distinct).
    - `report_only`, empty spec, and odd spec: empty
      graph; copy_source; keep 320×180 / 48 frames; SHA
      identical to the source. Odd target →
      `invalidScaleSpec`.
    - Identity controls (not a pass):
      `scale=320:180:flags=lanczos` and bare `scale`
      both have the source pixel SHA.
    - Source tagged SAR 10:11, then 2× lanczos +
      `setsar=1`: pixel SHA still
      `7bf11c94ba22dd09cbb687665e829bd08438c888e81aaeb169e692f2d6a5ddb4`,
      output SAR 1:1. The same 2× lanczos without
      `setsar` has the identical pixel SHA, confirming
      that pixel SHA alone cannot prove `setsar` was
      written.
    - Same-target `crop=640:360` failed as expected
      (crop larger than the source). `pad=640:360` SHA
      `43b216d5c3d76f3c448162c3b74ae3002e18020d0d2173b154f193283845bf25`
      ≠ lanczos and is not a pass.
    Temporary workdirs were removed; the repo had no
    leftover media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `crop` / `pad` / `zoompan` implementation
  or E2E stand-in, no `enable=`, no bare `scale` or
  `scale=W:H` without `flags=` as an applied graph, no
  invented target size, `report_only` / missing / odd /
  invalid are empty graphs, catalog graphs lock
  `flags=lanczos` and `setsar=1`, must-not-modify trees
  including `delivery_fillborders/`, `letterbox_crop/`,
  and `render/ai_pipeline_render_compiler.dart`
  untouched, public 87-task counts stay 0/62/12/13
  (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `cca0243a11ddfc84efc203d3563a4aa6b91a842e`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p33-shear` @ `16dea208`,
  `/workspace/studio-p33-chromashift` @ `4717c7b4`, and
  `/workspace/studio-p33-extrastereo` @ `9286ec54` were
  left untouched. No other Phase 33 increments were
  replayed in this commit, and 33.04 / 33.05 were not
  started. This commit writes only ADR 0533. ADR numbers
  0535 and 0536 remain reserved and unwritten (0532 and
  0534 already exist).

