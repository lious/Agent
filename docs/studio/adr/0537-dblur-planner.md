# ADR 0537 — Keep-size dblur planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 34.01

## Context

Phase 34 is a directional-blur, delivery-crop, exposure-
compensation, and dynamic-audio-normalization suite. Editors
need a Web-safe planner that, given a caller-declared
`angle` / `radius` or a catalogued preset, emits a
deterministic FFmpeg 7.1.5 `dblur` graph that applies a
keep-size directional blur, writes every locked key, and
does not invent automatic angle or radius detection and
does not substitute `gblur`, `avgblur`, `boxblur`, `tmix`,
or `mpdecimate`. The work belongs in
`packages/studio_motion_fx/lib/src/dblur/`.
`shear/`, `inverse_telecine/`, `keystone_perspective/`,
`deskew_rotate/`, `expand_rotate/`, `social_fit/`,
`deinterlace/`, `freeze_hold/`, `bookend_fade/`,
`stabilization/`, `edit_transitions/`, `delivery/`,
`delivery_bumpers/`, `chroma_key/`, `titles/`,
`thumbnail/`, `masking/`, `matting/`, `camera/`,
`auto_reframe.dart`, `platform_safe_zone.dart`,
`caption_burnin/`, and `studio_prefab_assets` were left
untouched. Isolated replay kept dest barrel order (ending
in `shear` after 33.01) and only appended
`export 'src/dblur/dblur.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not
claim a reserved ADR number in the originating clone, and
must not wire the default workbench (reserved for 34.05).
Dest had already moved to
`097c3eb869eb38596357ace97a6a72660f48d9f3` (34.03 / ADR
0539) since the clone's unique parent
`500977cb5ce2f5db297a8530e268b92b1550674e` (Phase 34
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `40f987565b9c14e851bd7bdd2dee0aaea2ffbc94`.

Phase 33 had grouped `dblur` with `mpdecimate` / `gblur` /
`avgblur` / `boxblur` under “会改帧数，或与隐私模糊 /
已有降噪重叠”. Live FFmpeg 7.1.5-0+deb13u1
(`/usr/bin/ffmpeg`) was independently re-probed: `dblur`
keeps 320×180 and 48 frames on the official plate, so the
“would change frame count” reason no longer holds for
`dblur`. This increment reopens **only** `dblur`.
`gblur` / `avgblur` / `boxblur` / `mpdecimate` / `tmix`
stay rejected and must not be added as planners or used
as a passing stand-in.

Live FFmpeg 7.1.5 on this host has two traps that this
increment must not treat as a pass or as `report_only`:

- A bare `dblur` **is applied**. It is bit-identical with
  `dblur=angle=45:radius=5:planes=15` (diagonal SHA
  `43d11f6911ff1f5ed277e1ab04f96f2d94dcd6cea0267d6d57373ef481d996e0`,
  Y MAD 7.812218, peak 137) and must never be emitted as
  `report_only` or as an identity no-op.
- `radius=0` (any angle) is bit-identity with the source
  SHA `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`
  and cannot be claimed as an applied blur. A missing
  radius or `radius=0` yields `insufficientDblurSpec` and
  an empty graph.

Applied graphs always write all three keys in this
binary's order: `angle`, `radius`, `planes=15`. The
locked string includes `[0:v]` / `[vout]` and appends
`format=yuv420p` on the export graph (same policy as
`shear`). `enable=` is never emitted. Out-of-range angle
(outside [0, 360]) or radius (outside [0, 8192]) or a
non-finite value yields `invalidDblurSpec` and an empty
graph; values are not clamped. Acceptance must prove that
applied presets keep 320×180 / 24 fps / 48 frames /
2.000 s. `gblur=sigma=5` (SHA
`ebd4d9c4d7d07a3e0bf38cfb5b6c5db8c85d3f42227eff99c71f4eb75d87d7ca`)
and `tmix=frames=5` (SHA
`f297ce64b96b018e9dddfffcba2ae341a41045c0c277046a0914aa2f04192954`)
are recorded as contrasts, not a pass.

`report_only` must be an empty graph that echoes the
declared `angle` / `radius` / `planes` and frame size,
never a default or bare `dblur`. The workbench default is
`dblur_horizontal`.

## Decision

1. **`DblurPlanner`** accepts a `DblurRequest` (including
   catalogued presets) and compiles a `DblurPlan`. The
   planner does not spawn FFmpeg, does not invent angle
   or radius detection, does not read the clock, and does
   not use a RNG. Catalog applied graphs write every
   locked key, include `[0:v]` / `[vout]`, append
   `format=yuv420p` on the export path, and never emit
   `enable=` or a bare `dblur`. Legal windows are
   `angle` ∈ [0, 360] and `radius` ∈ [0, 8192], with
   `planes` locked to 15. A missing radius or
   `radius=0` yields `insufficientDblurSpec` and an empty
   graph. An out-of-range or non-finite value yields
   `invalidDblurSpec` and an empty graph; values are not
   clamped. Isolated workbench / state-key prefixes
   reserved for later assembly are `directionalBlur*` /
   `p34-dblur-*`, never `frameShear*` / `p33-shear-*` /
   `inverseTelecine*` / `p32-ivtc-*` /
   `keystonePerspective*` / `deskewRotate*` /
   `expandRotate*` / `freezeHold*` / `socialFit*` /
   `deinterlace*`.

2. **Four catalogued applied presets plus `report_only`.**
   Locked applied graphs, trailing `format=yuv420p`.
   Workbench default is `dblur_horizontal`
   (`dblurDefaultPresetId`).

   - `dblur_horizontal` —
     `[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]`
   - `dblur_diagonal` —
     `[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout]`
   - `dblur_vertical` —
     `[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]`
   - `dblur_strong` —
     `[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]`
   - `report_only` — empty filter graph; Dart export name
     `dblurReportOnlyId`, wire id still `report_only`;
     echoes the declared angle / radius / planes and
     frame size

3. **`studio_motion_fx.dart`** on dest keeps the existing
   order and appends only
   `export 'src/dblur/dblur.dart';`
   after `shear`. This module only **plans a
   caller-declared keep-size `dblur`**; it does not
   replace shear, keystone perspective, deskew,
   expand-rotate, inverse telecine, or stabilization, and
   it does not add a `gblur` / `avgblur` / `boxblur` /
   `tmix` / `mpdecimate` planner.

4. **`tools/local_render_ai/dblur_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw `yuv420p`,
   compiles the catalog graphs without launching FFmpeg from
   the planner, applies the graphs with `/usr/bin/ffmpeg`
   7.1.5, and measures raw full-frame SHA plus Y MAD (not
   decoder-expanded RGB). A bare `dblur` and an explicit
   `radius=0` graph are recorded as contrasts (not emitted
   by the planner). `gblur=sigma=5` and `tmix=frames=5` on
   the same plate are recorded as contrasts, not a pass.
   Temporary media lives under a unique `mktemp` directory
   `/tmp/studio_p34_dblur_e2e.XXXXXX` (or under
   `STUDIO_P34_DBLUR_E2E_DIR` when set) and is removed on
   exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/dblur/` sources and `test/dblur_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire directional blur into the
  default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p34-dblur` @
  `40f987565b9c14e851bd7bdd2dee0aaea2ffbc94` onto dest HEAD
  `097c3eb869eb38596357ace97a6a72660f48d9f3` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **558**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **596/596**
    (live dest baseline 558 + **38/38** in
    `dblur_test.dart`)
  - `bash tools/local_render_ai/dblur_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script not
    modified. Helpers used `python3`. Workdir
    `/tmp/studio_p34_dblur_e2e.sQIkOs` (unique `mktemp`,
    cleaned on exit). Measurements are on raw `yuv420p`.
    Size 320×180, 48 frames, duration 2.000 s on every
    applied and copy_source path (4147200 bytes).
    - Source full-frame SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`.
    - `dblur_horizontal`: SHA
      `ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987`.
    - `dblur_diagonal`: SHA
      `43d11f6911ff1f5ed277e1ab04f96f2d94dcd6cea0267d6d57373ef481d996e0`;
      Y MAD 7.812218, peak 137.
    - `dblur_vertical`: SHA
      `6ca9f1ffd2e2d86adacc99221e5588f557c7a233473bab7871804200313e3d30`.
    - `dblur_strong`: SHA
      `6451d8b2263e05e31fcfa74ef407b90221af8709e40a76594739ad7a110aab2c`.
    - `report_only`, empty spec, `radius=0`, and
      out-of-range: empty graph; full-frame SHA identical
      to the source (copy_source). Missing / `radius=0` →
      `insufficientDblurSpec`; out-of-range →
      `invalidDblurSpec`.
    - Bare `dblur` contrast (not emitted by the planner,
      not a pass): SHA equals diagonal
      `43d11f6911ff1f5ed277e1ab04f96f2d94dcd6cea0267d6d57373ef481d996e0`,
      Y MAD 7.812218 — not identity, not `report_only`.
    - Explicit `radius=0` control (not emitted): SHA
      equals the source (identity), so it cannot count as
      an applied blur.
    - `gblur=sigma=5` contrast (not a pass): SHA
      `ebd4d9c4d7d07a3e0bf38cfb5b6c5db8c85d3f42227eff99c71f4eb75d87d7ca`.
    - `tmix=frames=5` contrast (not a pass): SHA
      `f297ce64b96b018e9dddfffcba2ae341a41045c0c277046a0914aa2f04192954`.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `gblur` / `avgblur` / `boxblur` / `tmix` /
  `mpdecimate` implementation or E2E stand-in, no
  `enable=`, no bare `dblur` as an applied graph, no
  reused `frameShear*` / `p33-shear-*` / `inverseTelecine*`
  error codes or state keys, no invented angle or radius
  detection, `report_only` / missing / `radius=0` /
  invalid are empty graphs, catalog graphs lock all three
  keys with trailing `format=yuv420p`, must-not-modify
  trees including `shear/`, `inverse_telecine/`,
  `keystone_perspective/`, `deskew_rotate/`,
  `expand_rotate/`, and `stabilization/` untouched, public
  87-task counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `40f987565b9c14e851bd7bdd2dee0aaea2ffbc94`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p34-delivery-crop`,
  `/workspace/studio-p34-dynaudnorm`, and
  `/workspace/studio-p34-exposure` were left untouched.
  No other Phase 34 increments were replayed in this
  commit, and 34.02 / 34.04 / 34.05 were not started.
  This commit writes only ADR 0537. ADR 0539 already
  exists from 34.03. ADR numbers 0538, 0540, and 0541
  remain reserved and unwritten.
