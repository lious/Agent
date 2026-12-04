# ADR 0539 — Exposure planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 34.03

## Context

Phase 34 is a directional-blur, delivery-crop, exposure-
compensation, and dynamic-audio-normalization suite. Editors
need a Web-safe planner that, given a caller-declared
`exposure` / `black` or a catalogued preset, emits a
deterministic FFmpeg 7.1.5 `exposure` graph for EV
compensation, without inventing automatic metering, without
appending `format=yuv420p`, and without substituting `eq`,
`vibrance`, `curves`, `hue`, `colorbalance`, `chromashift`,
or `chromanr`. The work belongs in
`packages/studio_color_hdr/lib/src/exposure/`.
`chromashift/`, `chromanr/`, `denoise/`, `deflicker/`,
`broadcast_legalize/`, `scopes/`, `look_match/`,
`batch_match/`, `color_match/`, `color_lut.dart`,
`tonemap.dart`, `optical/`, `qualifier/`, `white_balance/`,
`sharpen/`, `deband/`, `deblock/`, and
`colorspace_matrix/` were left untouched. Isolated replay
kept dest barrel order (ending in `chromashift` after
33.03) and only appended
`export 'src/exposure/exposure.dart';`. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not
claim a reserved ADR number in the originating clone, and
must not wire the default workbench (reserved for 34.05).
Dest HEAD was still the Phase 34 plan
`500977cb5ce2f5db297a8530e268b92b1550674e`, which is also
the clone's unique parent; file contents were copied onto
the current tip rather than cherry-picking or
fast-forwarding the clone SHA
`ab51783419a2d34aeafb965e882538aea316b6f2`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) treats a
bare `exposure` and an explicit `exposure=0:black=0` as
**not** identity. On the official `testsrc2` 320×180 /
24 fps / 2.000 s plate both graphs share SHA
`a1c1f81182288973a8764130a3a4d86abe6d75c8a258d4e852ee71d71820c376`,
Y MAD 0.274981, U MAD 1.623712, V MAD 2.400791, and about
11.31% of Y samples change. Those graphs must not count as
applied, as `report_only`, or as “already compensated with
an unchanged picture”. A missing declaration or a resulting
`exposure=0` and `black=0` yields
`insufficientExposureSpec` and an empty graph. An out-of-
range or non-finite value, or an unknown preset, yields
`invalidExposureSpec` and an empty graph; values are not
clamped. Applied graphs write both keys in this order:
`exposure`, `black`. The locked string includes the
`[0:v]` / `[vout]` labels and does **not** append
`format=yuv420p` (same policy as `chromashift` /
`chromanr`). The workbench default is
`exposure_plus_half`. Acceptance measures raw Y, U, and V
planes (not decoder-expanded RGB). The same plate under
`eq=brightness=0.5` produces SHA
`c7f316dc78c2e2a6dbbfe4c4cd19188508846b0171b4818c76a1069b5dd6447e`
(≠ plus_half), and default / `intensity=0` `vibrance`
shares SHA
`9978cf3eb0ef6de745a95881c38d18eecd3c3066070a7d08d9541840c9c20001`;
neither may be used as the implementation or as a passing
E2E stand-in.

`report_only` must be an empty graph that echoes the
declared `exposure` / `black` and frame size, never a
default or bare `exposure`.

## Decision

1. **`ExposurePlanner`** accepts a request (or
   `planPreset`) and compiles an `ExposurePlan` (schema
   `studio.exposure.v1`). The planner does not spawn
   FFmpeg, does not invent automatic exposure metering,
   does not read the clock, and does not use a RNG.
   Catalog applied graphs write every locked key, include
   `[0:v]` / `[vout]`, and do not append `format=yuv420p`.
   The planner never emits `enable=` or a bare `exposure`.
   Legal windows are `exposure` ∈ [−3, 3] and `black` ∈
   [−1, 1]. A missing declaration with no known preset, or
   a resulting `exposure=0` and `black=0`, yields
   `insufficientExposureSpec` and an empty graph. An
   out-of-range or non-finite value, or an unknown preset
   (catalog `fromId` also uses `EXPOSURE_UNKNOWN_PRESET`)
   yields `invalidExposureSpec` and an empty graph; values
   are not clamped. These codes and the isolated state keys
   `exposureComp*` / `p34-exposure-*` are not
   `chromaShift*` / `p33-chromashift-*`, `chromaNr*` or
   `denoise*` codes or keys. A successful applying plan
   records `EXPOSURE_APPLIED`. `report_only` echoes the
   declared `exposure` / `black` and frame size, emits an
   empty graph, and records `EXPOSURE_REPORT_ONLY`.

2. **Three catalogued applied presets plus `report_only`.**
   Locked applied graphs, no trailing `format=yuv420p`.
   Workbench default is `exposure_plus_half`.

   - `exposure_plus_half` —
     `[0:v]exposure=exposure=0.5:black=0[vout]`
     (plan hash
     `sha256:4d1fdab1afc9df214ef8b21af66733e7c3b7a20b4f9846e2a7321e7fe97a3ac4`)
   - `exposure_plus_1` —
     `[0:v]exposure=exposure=1:black=0[vout]`
     (plan hash
     `sha256:89ba12e4b8cc4d90d786add0d1bd325298a3a95c6d953e608cf4fbc91ed211ca`)
   - `exposure_minus_1` —
     `[0:v]exposure=exposure=-1:black=0[vout]`
     (plan hash
     `sha256:4c7243de5d6328125bf1a5a2a100771b39f99afd97b265fab6f2e9c2ccba8c69`)
   - `report_only` — empty filter graph; echoes the
     declared exposure/black and frame size (plan hash
     `sha256:511750b23480848e94ca7098d1d18af02873fc5ddfcead18312b54185b92c8fa`)

3. **`studio_color_hdr.dart`** on dest keeps the existing
   order and appends only
   `export 'src/exposure/exposure.dart';`
   after `chromashift`. This module only **plans a
   caller-declared `exposure`**; it does not replace the
   existing `chromashift/` or `chromanr/` planners, denoise,
   deband, deblock, sharpen, white-balance, or
   colorspace-matrix, and it does not add a `vibrance` /
   `eq` / `curves` / `hue` / `colorbalance` planner.

4. **`tools/local_render_ai/exposure_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw `yuv420p`,
   compiles the catalog graphs without launching FFmpeg from
   the planner, applies the graphs with `/usr/bin/ffmpeg`
   7.1.5, and measures *code values* on raw Y, U, and V
   planes (not decoder-expanded RGB). A bare `exposure`,
   `exposure=0:black=0` applied as a contrast (not emitted
   by the planner), `eq=brightness=0.5`, and default /
   `intensity=0` `vibrance` on the same plate are recorded
   as contrasts, not a pass. Temporary media lives under a
   unique `mktemp` directory
   `/tmp/studio_p34_exposure_e2e.XXXXXX` (or
   `STUDIO_P34_EXPOSURE_E2E_DIR` when set) and is removed
   on exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/exposure/` sources and
  `test/exposure_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire exposure compensation into
  the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p34-exposure` @
  `ab51783419a2d34aeafb965e882538aea316b6f2` onto dest HEAD
  `500977cb5ce2f5db297a8530e268b92b1550674e` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **435**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **461/461**
    (live dest baseline 435 + **26/26** in
    `exposure_test.dart`)
  - `bash tools/local_render_ai/exposure_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script not
    modified. Helpers used `python3`. Workdir
    `/tmp/studio_p34_exposure_e2e.wtnA3d` (unique `mktemp`,
    cleaned on exit). Measurements are on raw `yuv420p`
    planes. Size 320×180, 48 frames, duration 2.000 s on
    every applied and copy_source path.
    - Source full-frame SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`;
      source means Y 121.598, U 130.090, V 127.228.
    - `exposure_plus_half`: full-frame SHA
      `254cb3a2565fad9f34f4e81668d2f164c600e5069c30bba975b69471a641590f`;
      Y mean 126.770, Y MAD 5.174635, U MAD 2.682025,
      V MAD 3.323398.
    - `exposure_plus_1`: full-frame SHA
      `51c89b23179cde67317e8155d74a05dce18d2db76e17f83dbed40dcc672ab351`;
      Y mean 130.604, Y MAD 9.006904, U MAD 4.043121,
      V MAD 4.881606.
    - `exposure_minus_1`: full-frame SHA
      `7106a8df4a1634a93ba730b4d6c897fe57e6ff04b2c355ccce745c82c6c20aa7`;
      Y mean 69.044, Y MAD 52.554943, U MAD 35.119878,
      V MAD 34.203885.
    - Optional contrast `exposure=1:black=0.05` (caller
      graph, not a catalog preset): SHA
      `15b5e3a75d7bf384ae8833b1e53727d1bc4420841edbc61ada9e9eda8f1c980a`
      (≠ plus_1); Y mean 129.401, Y MAD 7.831532,
      U MAD 3.741693, V MAD 4.520124.
    - `report_only`, empty spec, double-zero
      (`exposure=0` and `black=0` as a planner request),
      and out-of-range: empty graph; full-frame SHA
      identical to the source (copy_source). Missing /
      double-zero → `insufficientExposureSpec`;
      out-of-range → `invalidExposureSpec`.
    - Bare `exposure` and applied
      `exposure=0:black=0` contrast (not emitted by the
      planner, not a pass): both SHA
      `a1c1f81182288973a8764130a3a4d86abe6d75c8a258d4e852ee71d71820c376`,
      Y mean 121.723, Y MAD 0.274981, U MAD 1.623712,
      V MAD 2.400791, about 11.31% of Y samples changed.
      Not identity, not `report_only`.
    - `eq=brightness=0.5` contrast (not a pass): full-
      frame SHA
      `c7f316dc78c2e2a6dbbfe4c4cd19188508846b0171b4818c76a1069b5dd6447e`
      (≠ plus_half); Y MAD 104.883347, U/V MAD 0.000000
      on this plate.
    - Default and `intensity=0` `vibrance` contrast
      (not a pass): both SHA
      `9978cf3eb0ef6de745a95881c38d18eecd3c3066070a7d08d9541840c9c20001`;
      Y MAD 0.428203, U MAD 0.922863, V MAD 0.989021.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `eq` / `vibrance` / `curves` / `hue` /
  `colorbalance` implementation or E2E stand-in, no
  `enable=`, no bare `exposure` as an applied graph, no
  trailing `format=yuv420p`, no reused `chromaShift*` /
  `p33-chromashift-*` / `chromaNr*` / `denoise*` error
  codes or state keys, no invented automatic metering,
  `report_only` / missing / double-zero / invalid are empty
  graphs, catalog graphs lock both keys without trailing
  `format=yuv420p`, must-not-modify trees including
  `chromashift/`, `chromanr/`, `denoise/`, `deband/`,
  `deblock/`, and `colorspace_matrix/` untouched, public
  87-task counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `ab51783419a2d34aeafb965e882538aea316b6f2`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p34-dblur`,
  `/workspace/studio-p34-delivery-crop`, and
  `/workspace/studio-p34-dynaudnorm` were left untouched.
  No other Phase 34 increments were replayed in this
  commit, and 34.01 / 34.02 / 34.04 / 34.05 were not
  started. This commit writes only ADR 0539. ADR numbers
  0537, 0538, 0540, and 0541 remain reserved and unwritten.
