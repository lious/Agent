# ADR 0544 — Colorhold planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 35.03

## Context

Phase 35 is an edge-preserving soft-blur, delivery black
duration-pad, selective color-hold, and program audio silence-pad
suite. Editors need a Web-safe planner that, given a
caller-declared key `color` / `similarity` / `blend` or a
catalogued preset, emits a deterministic FFmpeg 7.1.5
`colorhold` sandwich graph that keeps the declared key color
and grays the rest, without inventing automatic key-color
detection, without omitting the `format=gbrp` ingress, and
without substituting `selectivecolor`, `eq`, `hue`,
`vibrance`, `colorbalance`, or `chromashift`. The work belongs
in `packages/studio_color_hdr/lib/src/colorhold/`.
`exposure/`, `chromashift/`, `chromanr/`, `denoise/`,
`deflicker/`, `broadcast_legalize/`, `scopes/`, `look_match/`,
`batch_match/`, `color_match/`, `color_lut.dart`,
`tonemap.dart`, `optical/`, `qualifier/`, `white_balance/`,
`sharpen/`, `deband/`, `deblock/`, and
`colorspace_matrix/` were left untouched. Isolated replay
kept dest barrel order (ending in `exposure` after 34.03)
and only appended `export 'src/colorhold/colorhold.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 35.05). Dest HEAD was still the
Phase 35 plan `56ad24c829a9fe8f9b548cda92bd2e1a006d2348`,
which is also the clone's unique parent; file contents were
copied onto the current tip rather than cherry-picking or
fast-forwarding the clone SHA
`ee19c2cfa0c421847b67c8a40820a4a22a2df362`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) treats a
bare `colorhold` as **not** identity. On the official
`testsrc2` 320×180 / 24 fps / 2.000 s raw yuv420p plate a
bare filter yields SHA
`8c333182b25c44e4eddeba9a2e1f74c843562d28313efe9e969bef01874dc39e`
(Y MAD 33.984667) and must never count as `report_only`.
The same plate under the locked gbrp sandwich with
`color=black:similarity=1:blend=1` is still **not**
identity (SHA
`2d2e09d76e0d7516d3238e1fea3cc0af5cd7e2753b37667bcf546ee31b74a714`,
Y MAD 0.424741) and must go through the sandwich graph,
never `report_only`. Applying the same red parameters
directly on yuv420p without `format=gbrp` produces SHA
`036b97370c46373c92b947a0168742da6455a86c476cf0891be7933a0c0ba05c`,
which differs from the locked sandwich SHA and is not a
pass. `color=0xFF0000` is bit-identical to `color=red` on
this host. A missing color+preset yields
`insufficientColorholdSpec` and an empty graph. An
out-of-range or non-finite value, or an unknown preset,
yields `invalidColorholdSpec` and an empty graph; values
are not clamped. Applied graphs write every key in this
order: `color`, `similarity`, `blend` (with `blend` as
`0.0` on catalog presets). The locked string includes the
`[0:v]` / `[vout]` labels and the
`format=gbrp,…,format=yuv420p` sandwich. The workbench
default is `colorhold_red`. Acceptance measures raw Y, U,
and V planes (not decoder-expanded RGB). Contrasts
`selectivecolor`, `eq`, `hue`, `vibrance`, `colorbalance`,
and `chromashift` on the same plate do not match the locked
SHAs and may not be used as the implementation or as a
passing E2E stand-in.

`report_only` must be an empty graph that echoes the
declared color / similarity / blend and frame size, never a
default or bare `colorhold`.

## Decision

1. **`ColorholdPlanner`** accepts a request (or
   `planPreset`) and compiles a `ColorholdPlan`. The
   planner does not spawn FFmpeg, does not invent automatic
   key-color detection, does not read the clock, and does
   not use a RNG. Catalog applied graphs write every locked
   key, include `[0:v]` / `[vout]`, and always emit the
   `format=gbrp` / `format=yuv420p` sandwich. The planner
   never emits `enable=` or a bare `colorhold`. Legal
   windows are `similarity` ∈ (0, 1] and `blend` ∈ [0, 1]
   with a non-empty key color. A missing color+preset
   yields `insufficientColorholdSpec` and an empty graph.
   An out-of-range or non-finite value, or an unknown
   preset, yields `invalidColorholdSpec` and an empty
   graph; values are not clamped. These codes and the
   isolated state keys `colorHold*` / `p35-colorhold-*`
   are not `exposureComp*` / `p34-exposure-*`,
   `chromaShift*` / `p33-chromashift-*`, `chromaNr*`, or
   `denoise*` codes or keys. `report_only` echoes the
   declared parameters and frame size and emits an empty
   graph.

2. **Two catalogued applied presets plus `report_only`.**
   Locked applied graphs always write the gbrp sandwich.
   Workbench default is `colorhold_red`.

   - `colorhold_red` —
     `[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`
     (plan hash
     `sha256:cf12883e53a2c8b55415e11147c5b673904bc1a60d3bc3fde47b804f662beb13`)
   - `colorhold_blue` —
     `[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]`
     (plan hash
     `sha256:f9e524870a427ab773e154deeed8caf3913d6475637bcb31e01ec9591e1feb5f`)
   - `report_only` — empty filter graph; echoes the
     declared color/similarity/blend and frame size (plan
     hash
     `sha256:84870beab47f55a01c54e6bfbeb4ad092d96dfb646bda54b5c7ef3ffe47dcb15`)

3. **`studio_color_hdr.dart`** on dest keeps the existing
   order and appends only
   `export 'src/colorhold/colorhold.dart';`
   after `exposure`. This module only **plans a
   caller-declared `colorhold`**; it does not replace the
   existing `exposure/`, `chromashift/`, or `chromanr/`
   planners, denoise, deband, deblock, sharpen,
   white-balance, or colorspace-matrix, and it does not
   add a `selectivecolor` / `eq` / `hue` / `vibrance` /
   `colorbalance` planner.

4. **`tools/local_render_ai/colorhold_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw `yuv420p`,
   compiles the catalog graphs without launching FFmpeg
   from the planner, applies the graphs with
   `/usr/bin/ffmpeg` 7.1.5, and measures *code values* on
   raw Y, U, and V planes (not decoder-expanded RGB). A
   bare `colorhold`, a yuv-direct red apply without
   `format=gbrp`, `color=black:similarity=1:blend=1` as a
   sandwich contrast (not `report_only`), `selectivecolor`,
   `eq`, `hue`, `vibrance`, `colorbalance`, and
   `chromashift` on the same plate are recorded as
   contrasts, not a pass. Temporary media lives under a
   unique directory (or `STUDIO_P35_COLORHOLD_E2E_DIR` when
   set) and is removed on exit. The official script was
   not modified for this replay.

## Consequences

- New `lib/src/colorhold/` sources and
  `test/colorhold_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire colorhold into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p35-colorhold` @
  `ee19c2cfa0c421847b67c8a40820a4a22a2df362` onto dest HEAD
  `56ad24c829a9fe8f9b548cda92bd2e1a006d2348` in
  `/workspace/agent-foundation-20261125` (2026-12-07,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **461**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **486/486**
    (live dest baseline 461 + **25/25** in
    `colorhold_test.dart`)
  - `bash tools/local_render_ai/colorhold_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Workdir `/tmp/studio_p35_colorhold_verify` via
    `STUDIO_P35_COLORHOLD_E2E_DIR`. Measurements are on
    raw `yuv420p` planes. Size 320×180, 48 frames,
    duration 2.000 s on every applied and copy_source
    path.
    - Source full-frame SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`;
      source means Y 121.598, U 130.090, V 127.228.
    - `colorhold_red` sandwich: full-frame SHA
      `747ab8af9849da3fda4972d1692e3b4d0f84b4528aad0273a2d668e89ac70fc1`;
      Y/U/V MAD 33.004057 / 63.855143 / 51.731087; means
      120.094 / 122.684 / 143.114.
    - `colorhold_blue` sandwich: full-frame SHA
      `8ac844d6e3555545f92c4b5927cc1f9b6fc51f6d761be3d461388252c62ac5c3`;
      Y/U/V MAD 26.418002 / 51.001421 / 63.566985; means
      113.266 / 146.220 / 125.024.
    - `color=0xFF0000` bit-identical to `color=red`
      (`color_red_equals_0xFF0000=1`).
    - yuv-direct red (no `format=gbrp`): SHA
      `036b97370c46373c92b947a0168742da6455a86c476cf0891be7933a0c0ba05c`
      ≠ sandwich (`gbrp_sandwich_differs_from_yuv_passthrough=1`).
    - bare `colorhold`: SHA
      `8c333182b25c44e4eddeba9a2e1f74c843562d28313efe9e969bef01874dc39e`,
      Y MAD 33.984667; not identity.
    - `color=black:similarity=1:blend=1` sandwich: SHA
      `2d2e09d76e0d7516d3238e1fea3cc0af5cd7e2753b37667bcf546ee31b74a714`,
      Y MAD 0.424741; not identity; planner emits sandwich,
      not `report_only`.
    - `report_only` / empty-spec / out-of-range: empty
      graph, copy_source, SHA equals source; empty-spec
      error `insufficientColorholdSpec`; out-of-range
      `invalidColorholdSpec`.
    - Contrasts `selectivecolor` / `eq` / `hue` /
      `vibrance` / `colorbalance` / `chromashift` do not
      match locked colorhold SHAs
      (`impersonators_do_not_match_colorhold=1`).

- `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
  untouched. Public 87-task counts stay `0/62/12/13`.
  SQLite `user_version = 9`, frozen tests, and
  `remainingAcceptance` untouched. No Phase 35 ADR other
  than this 0544 was written in this commit (0542 / 0543 /
  0545 / 0546 remain reserved). Teammate clone
  `/workspace/studio-p35-colorhold` was left untouched at
  `ee19c2cfa0c421847b67c8a40820a4a22a2df362`.
