# ADR 0524 — Colorspace-matrix planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 31.03

## Context

Phase 31 is a keystone, delivery-delogo, colorspace-matrix, and
mains-hum suite. Editors need a Web-safe planner that, given
frame size / frame rate / duration plus a caller-declared input
and output matrix and range, or a catalogued preset, emits a
deterministic FFmpeg 7.1.5 `colorspace` graph for SDR matrix
conversion (601/170M/470BG-equivalent → 709 and the reverse
525 path), without reading container
`colorspace` / `color_primaries` tags, without inventing an
"auto-detect 601" path, and without substituting
`colormatrix`, `zscale`, `tonemap`, `limiter`, `eq` /
`curves` / `hue` / `colorbalance`, LUT, optical CPU looks,
white-balance, look-match, or Phase 11 CPU
`ColorSpaceTransformSpec`, and without expanding this planner
into broadcast legalize or HDR tonemap. The work belongs in
`packages/studio_color_hdr/lib/src/colorspace_matrix/`.
`denoise/`, `deflicker/`, `broadcast_legalize/`, `scopes/`,
`look_match/`, `batch_match/`, `color_match/` (including
`ColorSpaceTransformSpec`), `color_lut.dart`, `tonemap.dart`,
`optical/`, `qualifier/`, `white_balance/`, `sharpen/`,
`deband/`, and `deblock/` were left untouched. Isolated
replay kept dest barrel order (ending in `deblock` after
30.03) and only appended
`export 'src/colorspace_matrix/colorspace_matrix.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 31.05). Dest was still at the clone's unique
parent `057ead22fbc9ba575885059d1ee98556243f04c2` (Phase 31
plan); file contents were still copied onto the current tip
rather than fast-forwarding the clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) rejects a bare
`colorspace` filter with `Please specify output colorspace`.
`colormatrix=bt601:bt709` was measured during planning as a
much smaller change than the locked `colorspace` graph and
must not be substituted. A TV↔PC range-stretch preset is out
of scope: the planning probe on a lavfi `smptebars` plate did
not show a reliable 16–235 → 0–255 expand. The 601-625
`iall` token is locked to `bt601-6-625` (accepted by this
FFmpeg); `bt470bg` is documented as an equivalent and is
never emitted by catalog presets.

## Decision

1. **`ColorspaceMatrixPlanner`** accepts a request (or
   `planPreset`) and compiles a `ColorspaceMatrixPlan`
   (schema `studio.colorspace_matrix.v1`). The planner does
   not spawn FFmpeg, does not read container tags, does not
   invent auto-detection, does not read the clock, and does
   not use a RNG. Compiled `colorspace` keys are always
   written in this long-name order: `all`, then `iall`, then
   `range`, then `irange`, then `format`. Apply graphs always
   append `format=yuv420p`. The planner never emits `enable=`,
   `space=`, `ispace=`, or a bare `colorspace`. An incomplete
   declaration (missing input/output matrix or range) yields
   `insufficientColorspaceSpec` (alias
   `colorspaceMatrixInsufficientSpec`, same string) and an
   empty graph. A non-TV/TV declaration-only request yields
   `COLORSPACE_MATRIX_INVALID` and an empty graph; there is
   no TV↔PC preset. An unknown preset yields
   `COLORSPACE_MATRIX_UNKNOWN_PRESET`. A successful applying
   plan records `COLORSPACE_MATRIX_APPLIED`. `report_only`
   with a complete declaration echoes the declared matrix and
   range, emits an empty graph, and records
   `COLORSPACE_MATRIX_REPORT_ONLY`. `report_only` without a
   complete declaration is `insufficientColorspaceSpec` and
   an empty graph.

2. **Four catalogued presets.** Locked applying graphs,
   always `irange=tv:range=tv`:

   - `matrix_601_525_to_709` —
     `colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p`
     (plan hash
     `sha256:a158c12d298422f15f1a417f3c0d65a0f10481837209817cd94a89a60b4467ed`)
   - `matrix_601_625_to_709` —
     `colorspace=all=bt709:iall=bt601-6-625:range=tv:irange=tv:format=yuv420p`
     (plan hash
     `sha256:393bc7725dfae7a6ae118b78b33692912ee88f5e5126c72e98361ea90a218ff4`).
     Catalog graphs do not emit `bt470bg`.
   - `matrix_709_to_601_525` —
     `colorspace=all=smpte170m:iall=bt709:range=tv:irange=tv:format=yuv420p`
     (plan hash
     `sha256:10ab7b6b0a42000c16934b2a06fa816af8915dac216fe731723eb801efc2fb82`)
   - `report_only` — empty filter graph; echoes declared
     matrix and range (plan hash with the E2E echo of
     smpte170m→bt709 / tv / tv:
     `sha256:c1873836615b5c6b76ce984e047b0a060f35bbbc1588006bae5f3d2398079ff1`)

3. **`studio_color_hdr.dart`** on dest keeps the existing
   order and appends only
   `export 'src/colorspace_matrix/colorspace_matrix.dart';`
   after `deblock`. This module only **plans a
   caller-declared SDR matrix convert**; it does not replace
   look-match, broadcast legalize, tonemap, or CPU
   `ColorSpaceTransformSpec`.

4. **`tools/local_render_ai/colorspace_matrix_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `smptebars` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw `yuv420p`,
   compiles the four catalog graphs without launching FFmpeg
   from the planner, applies the three applying graphs with
   `/usr/bin/ffmpeg` 7.1.5, and measures *code values* on raw
   YUV (not decoder-expanded RGB) at gray (22,40) and green
   (160,40). Temporary media lives under a unique `mktemp`
   directory `/tmp/studio_colorspace_matrix_e2e.XXXXXX` and
   is removed on exit. The official script was not modified
   for this replay.

## Consequences

- New `lib/src/colorspace_matrix/` sources and
  `test/colorspace_matrix_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p31-colorspace-matrix` @
  `c020fe59020a8cf2faf4cc2ae49894f82833a6b5` onto dest HEAD
  `057ead22fbc9ba575885059d1ee98556243f04c2` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **356**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **382/382**
    (live dest baseline 356 + **26/26** in
    `colorspace_matrix_test.dart`)
  - `bash tools/local_render_ai/colorspace_matrix_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Helpers used `/usr/bin/python3`. Workdir
    `/tmp/studio_colorspace_matrix_e2e.ilkIZH` (unique
    `mktemp`, cleaned on exit). Raw `yuv420p` source SHA
    `8266b2ee18599cac8ada2fb97da3bd7e2815c774a533e9e7557303c4e6a45e80`.
    Source gray (22,40) Y/U/V **180/128/128**; source green
    (160,40) **112/72/58**. Size 320×180, 48 frames, duration
    2.000 s on every path.
    - `matrix_601_525_to_709`: gray stayed **180/128/128**;
      green **112/72/58 → 136/60/67** (Y 112→136, Δ +24);
      pixel SHA
      `b552f9af773502f5243f2994f120f0e29412952c3e14822b5a7df13bf4044df8`
    - `matrix_601_625_to_709`: FFmpeg accepted
      `iall=bt601-6-625`; gray 180/128/128; green
      **128/69/40**; pixel SHA
      `52b4093becc0af37d7d4dc9b205dace0b761661e5d9592aa5c40f8eb8e3eeba6`
    - `matrix_709_to_601_525`: FFmpeg accepted; gray
      180/128/128; green **89/84/52**; pixel SHA
      `22ac9b978097c7224eeb4a3f7240a3f473f48e81a5a693dd0850d585309fc1d2`
    - `report_only`: empty graph; pixel SHA identical to
      the source
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `colormatrix` / `zscale` / `tonemap` /
  `limiter` / `eq` / LUT / optical / white-balance /
  look-match stand-ins, no invented container-tag or
  auto-601 detection, no TV↔PC preset, no bare
  `colorspace` graph, catalog 601-625 token locked to
  `bt601-6-625`, must-not-modify trees including
  `deblock/` and `color_match/` untouched, public 87-task
  counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `c020fe59020a8cf2faf4cc2ae49894f82833a6b5`, unmodified,
  push URL DISABLED. No other Phase 31 increments were
  replayed in this commit, and 31.05 workbench assembly was
  not started.
