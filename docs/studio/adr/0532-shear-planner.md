# ADR 0532 — Keep-size shear planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 33.01

## Context

Phase 33 is a shear, delivery-scale, chroma-shift, and
stereo-width suite. Editors need a Web-safe planner that,
given a caller-declared `shx` / `shy` (or a catalogued
preset), emits a deterministic FFmpeg 7.1.5 `shear` graph
that applies a keep-size parallelogram skew, fills newly
exposed edges with an explicit `fillcolor`, and does not
invent automatic skew detection, does not read a
stabilization rolling-shutter shear field, and does not
substitute `perspective`, `rotate`, `pad`, `crop`, or
`setsar`. The work belongs in
`packages/studio_motion_fx/lib/src/shear/`.
`inverse_telecine/`, `keystone_perspective/`,
`deskew_rotate/`, `expand_rotate/`, `social_fit/`,
`deinterlace/`, `freeze_hold/`, `bookend_fade/`,
`stabilization/`, `edit_transitions/`, `delivery/`,
`delivery_bumpers/`, `chroma_key/`, `titles/`,
`thumbnail/`, `masking/`, `matting/`, `camera/`,
`auto_reframe.dart`, `platform_safe_zone.dart`,
`caption_burnin/`, and `studio_prefab_assets` were left
untouched. Isolated replay kept dest barrel order (ending
in `inverse_telecine` after 32.01) and only appended
`export 'src/shear/shear.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not
claim a reserved ADR number in the originating clone, and
must not wire the default workbench (reserved for 33.05).
Dest had already moved to
`e352342b3be66b172c5f9fc3a1897e43b1e3b6f1` (33.03 / ADR
0534) since the clone's unique parent
`e3f315f824cdf31b0072417a6bfade556b4f0b98` (Phase 33
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `16dea20891e9fd71b74b40bc24c504eb6acd1428`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) has a
trap that this increment must not treat as a pass or as
`report_only`:

- A zero-factor graph
  `shear=shx=0:shy=0:fillcolor=black:interp=bilinear` and
  a bare `shear` are bit-identical with each other, but
  they are **not** identity versus the source (SHA
  `5e17834cd3a62b4b483cc688b615c969a94d09828a685f9c817448949f574faf`,
  Y MAD=1.073095, peak 194, about 0.87% of pixels
  changed). Those graphs must never be emitted as an
  applied path and must never be claimed as "applied with
  no visual change". A missing declaration or
  `shx=0` and `shy=0` yields `insufficientShearSpec` and
  an empty graph.

Applied graphs always write all four keys in this
binary's AVOptions order: `shx`, `shy`, `fillcolor`,
`interp`. The locked string includes `[0:v]` / `[vout]`
and appends `format=yuv420p` on the export graph. The
`c` alias is never written, and `enable=` is never
emitted. Out-of-range factors (outside [−2, 2]) or an
illegal `interp` / `fillcolor` yield `invalidShearSpec`
and an empty graph; values are not clamped. Acceptance
must prove that applied presets keep 320×180 / 24 fps /
48 frames / 2.000 s and that `fillcolor=black` actually
fills newly exposed edges (left-column Y=16 on the
horizontal preset). `perspective` and `rotate` are
recorded as contrasts, not a pass.

`report_only` must be an empty graph that echoes the
declared `shx` / `shy` / `fillcolor` / `interp` and frame
size, never a default or zero-factor `shear`.

## Decision

1. **`ShearPlanner`** accepts a `ShearRequest` (including
   catalogued presets) and compiles a `ShearPlan`. The
   planner does not spawn FFmpeg, does not invent skew
   detection, does not read a stabilization rolling-
   shutter field, does not read the clock, and does not
   use a RNG. Catalog applied graphs write every locked
   key, include `[0:v]` / `[vout]`, append
   `format=yuv420p` on the export path, and never emit
   `enable=` or a bare `shear`. Legal factor window is
   [−2, 2]; presets lock `fillcolor=black` and
   `interp=bilinear`. A missing complete declaration or a
   zero-factor vector yields `insufficientShearSpec` and
   an empty graph. An illegal interpolation, illegal
   fill color, or out-of-range factor yields
   `invalidShearSpec` and an empty graph; values are not
   clamped. Isolated workbench / state-key prefixes
   reserved for later assembly are `frameShear*` /
   `p33-shear-*`, never `inverseTelecine*` /
   `p32-ivtc-*` / `keystonePerspective*` /
   `deskewRotate*` / `expandRotate*`.

2. **Three catalogued presets.** Locked applied graphs:

   - `shear_horizontal` —
     `[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]`
   - `shear_vertical` —
     `[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]`
   - `report_only` — empty filter graph; Dart export name
     `shearReportOnlyId`, wire id still `report_only`;
     echoes the declared shx / shy / fillcolor / interp
     and frame size

3. **`studio_motion_fx.dart`** on dest keeps the existing
   order and appends only
   `export 'src/shear/shear.dart';`
   after `inverse_telecine`. This module only **plans a
   caller-declared keep-size `shear`**; it does not
   replace keystone perspective, deskew, expand-rotate,
   inverse telecine, or stabilization.

4. **`tools/local_render_ai/shear_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw
   `yuv420p`, compiles the catalog graphs without
   launching FFmpeg from the planner, applies the graphs
   with `/usr/bin/ffmpeg` 7.1.5, and measures raw Y
   planes (size, frame count, duration, SHA, Y MAD, and
   left-edge fill). A zero-factor / bare-`shear` control
   and `perspective` / `rotate` controls on the same
   plate are recorded as contrasts, not a pass.
   Temporary media lives under a unique `mktemp`
   directory `/tmp/studio_shear_e2e.XXXXXX` and is
   removed on exit. The official script was not modified
   for this replay.

## Consequences

- New `lib/src/shear/` sources and `test/shear_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire shear into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p33-shear` @
  `16dea20891e9fd71b74b40bc24c504eb6acd1428` onto dest
  HEAD `e352342b3be66b172c5f9fc3a1897e43b1e3b6f1` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **524**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **558/558**
    (live dest baseline 524 + **34/34** in
    `shear_test.dart`)
  - `bash tools/local_render_ai/shear_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script
    not modified. Helpers used `python3`. Workdir
    `/tmp/studio_shear_e2e.afcFYN` (unique `mktemp`,
    cleaned on exit). Measurements are on raw `yuv420p`.
    Size 320×180, 48 frames, duration 2.000000 s on every
    applied path (raw 4147200 bytes, frame size divides
    evenly).
    - Source `testsrc2` SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`.
    - `shear_horizontal`: SHA
      `6b762ec65928ce11d35a8644403eeba5e1a729f860569f5a0497cad6df43ca48`;
      Y MAD=14.720523 (peak 194); left-4-column near-black
      (Y≤20) fraction **0.4528** (source 0.0000);
      left column contains Y=16 (source does not). Size /
      rate / frames / duration held 320×180 / 24 fps /
      48 / 2.000000 s.
    - `shear_vertical`: SHA
      `19ba973f30f491b799bda630d6326d14b6c785ee3655c8c90b9b4499f87a9d1a`;
      Y MAD=13.158150; same geometry and duration.
    - `report_only`, empty spec, zero-factor request, and
      out-of-range: empty graph; copy_source; SHA
      identical to the source. Missing / zero-factor →
      `insufficientShearSpec`; out-of-range →
      `invalidShearSpec`.
    - Zero-factor control and bare `shear` control
      (planner does not emit these): identical SHA
      `5e17834cd3a62b4b483cc688b615c969a94d09828a685f9c817448949f574faf`,
      Y MAD=1.073095 (peak 194), not identity.
    - `perspective` / `rotate` contrasts (not a pass):
      perspective SHA
      `669856df751bae86a868f5e010fdee84a75f0f0644c4771f956cf0ea421460ae`;
      the rotate control on this plate happened to match
      the source SHA and is still not treated as a pass.
    Temporary workdirs were removed; the repo had no
    leftover media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `perspective` / `rotate` / `pad` / `crop`
  implementation or E2E stand-in, no `enable=`, no bare
  `shear` as an applied graph, no `c=` alias, no invented
  skew detection, `report_only` / missing / zero-factor /
  invalid are empty graphs, catalog graphs lock all four
  keys including `fillcolor=black` and `interp=bilinear`,
  must-not-modify trees including `inverse_telecine/`,
  `keystone_perspective/`, `deskew_rotate/`,
  `expand_rotate/`, and `stabilization/` untouched,
  public 87-task counts stay 0/62/12/13 (XD 0/8/1/1),
  LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `16dea20891e9fd71b74b40bc24c504eb6acd1428`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p33-chromashift` @ `4717c7b4`,
  `/workspace/studio-p33-delivery-scale` @ `cca0243a`,
  and `/workspace/studio-p33-extrastereo` @ `9286ec54`
  were left untouched. No other Phase 33 increments were
  replayed in this commit, and 33.02 / 33.04 / 33.05 were
  not started. This commit writes only ADR 0532. ADR
  numbers 0533, 0535, and 0536 remain reserved and
  unwritten (0534 already exists).

