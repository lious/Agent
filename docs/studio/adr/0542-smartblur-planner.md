# ADR 0542 — Keep-edge smartblur planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 35.01

## Context

Phase 35 is an edge-preserving soft-blur, delivery black
duration-pad, selective color-hold, and program audio
silence-pad suite. Editors need a Web-safe planner that,
given a caller-declared `luma_radius` / `luma_strength`
(and optional chroma / threshold) or a catalogued preset,
emits a deterministic FFmpeg 7.1.5 `smartblur` graph that
softens without crushing outlines, writes every locked
short key, and does not invent automatic strength detection
and does not substitute `gblur`, `dblur`, `avgblur`,
`boxblur`, or `hqdn3d`. The work belongs in
`packages/studio_motion_fx/lib/src/smartblur/`.
`dblur/`, `shear/`, `inverse_telecine/`,
`keystone_perspective/`, `deskew_rotate/`, `expand_rotate/`,
`social_fit/`, `deinterlace/`, `freeze_hold/`,
`bookend_fade/`, `stabilization/`, `edit_transitions/`,
`delivery/`, `delivery_bumpers/`, `chroma_key/`, `titles/`,
`thumbnail/`, `masking/`, `matting/`, `camera/`,
`auto_reframe.dart`, `platform_safe_zone.dart`,
`caption_burnin/`, and `studio_prefab_assets` were left
untouched. Isolated replay kept dest barrel order (ending
in `dblur` after 34.01) and only appended
`export 'src/smartblur/smartblur.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported
64-bit integer literals; caps use `(1 << 53) - 1`), must
not claim a reserved ADR number in the originating clone,
and must not wire the default workbench (reserved for
35.05 / ADR 0546). Dest had already moved through 35.03 /
ADR 0544, 35.02 / ADR 0543, and 35.04 / ADR 0545 to
`a870578d5095e867df23226b8e35626266f198b6` since the
clone's unique parent
`56ad24c829a9fe8f9b548cda92bd2e1a006d2348` (Phase 35
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `01cbfa2ab758ec44f97b014d6501bb25f183a46f`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) keeps
320×180 and 48 frames under `smartblur` on the official
plate. Traps that this increment must not treat as a pass
or as `report_only`:

- A bare `smartblur` **is applied**. It is bit-identical
  with writing all default keys
  `lr=1:ls=1:lt=0:cr=-0.9:cs=-2:ct=-31` (SHA
  `14604adc360d21fd3b54945fab175f9db8afbcdcaaefcd85e7fcfcb378daf64a`,
  Y0 MAD ≈ 2.220347) and must never be emitted as
  `report_only` or as an identity no-op, and must never
  count as proof of the locked mild/strong graphs.
- `ls=0` (e.g. `lr=0.1:ls=0`) is bit-level identity with
  the source (SHA
  `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`).
  The planner must emit an empty graph with
  `insufficientSmartblurSpec`, not an applied identity
  graph — even when `lr` is also out of range.
- Applied graphs write all six short keys in order `lr`,
  `ls`, `lt`, `cr`, `cs`, `ct`, then append
  `format=yuv420p`, with pad `vout`. Numbers drop trailing
  zeros (`1.5` not `1.50`). The planner never emits
  `enable=` or a bare `smartblur`.
- Contrasts `gblur=sigma=5` (SHA `ebd4d9c4…`),
  `dblur=angle=0:radius=5:planes=15` (SHA `ebc999fa…`),
  and `avgblur=sizeX=3` (SHA `9b0d3fe5…`) must not pass as
  smartblur.

Priority matches the dblur sibling:
`report_only` → missing strength / `ls=0` /
`insufficientSmartblurSpec` → out-of-range /
`invalidSmartblurSpec` (no clamp) → applied. Isolated
state keys are `smartBlur*` / `p35-smartblur-*`, not
`directionalBlur*` / `frameShear*` keys. The workbench
default is `smartblur_mild`. Acceptance measures raw
yuv420p planes (not decoder-expanded RGB).

`report_only` must be an empty graph that echoes the
declared lr/ls/lt/cr/cs/ct and frame size, never a default
or bare `smartblur`.

## Decision

1. **`SmartblurPlanner`** accepts a request (or
   `planPreset`) and compiles a `SmartblurPlan`. The
   planner does not spawn FFmpeg, does not invent automatic
   strength, does not read the clock, and does not use a
   RNG. Catalog applied graphs write every locked short
   key, include `[0:v]` / `[vout]`, and append
   `format=yuv420p`. The planner never emits `enable=` or
   a bare `smartblur`. Legal windows follow FFmpeg 7.1.5
   (`lr` ∈ [0.1, 5], `ls` ∈ [−1, 1], etc.). A missing
   strength or `ls=0` yields
   `insufficientSmartblurSpec` and an empty graph. An
   out-of-range or non-finite value yields
   `invalidSmartblurSpec` and an empty graph; values are
   not clamped. `report_only` echoes the declared
   parameters and frame size and emits an empty graph.

2. **Two catalogued applied presets plus `report_only`.**
   Locked applied graphs. Workbench default is
   `smartblur_mild`.

   - `smartblur_mild` —
     `[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`
   - `smartblur_strong` —
     `[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]`
   - `report_only` — empty filter graph; echoes the
     declared lr/ls/lt/cr/cs/ct and frame size

3. **`studio_motion_fx.dart`** on dest keeps the existing
   order and appends only
   `export 'src/smartblur/smartblur.dart';`
   after `dblur`. This module only **plans a
   caller-declared keep-edge soft blur**; it does not
   replace `dblur/`, `shear/`, or IVTC, and it does not
   add a `gblur` / `avgblur` / `boxblur` planner.

4. **`tools/local_render_ai/smartblur_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw
   `yuv420p`, compiles the catalog graphs without
   launching FFmpeg from the planner, applies the graphs
   with `/usr/bin/ffmpeg` 7.1.5, and measures raw plane
   SHAs and frame geometry. Bare `smartblur`, explicit
   default keys, `ls=0`, `gblur`, `dblur`, and `avgblur`
   on the same plate are recorded as contrasts / traps,
   not a pass. Temporary media lives under a unique
   directory (or `STUDIO_P35_SMARTBLUR_E2E_DIR` when set)
   and is removed on exit. The official script was not
   modified for this replay.

## Consequences

- New `lib/src/smartblur/` sources and
  `test/smartblur_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire smartblur into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p35-smartblur` @
  `01cbfa2ab758ec44f97b014d6501bb25f183a46f` onto dest HEAD
  `a870578d5095e867df23226b8e35626266f198b6` in
  `/workspace/agent-foundation-20261125` (2026-12-07,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **596**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **628/628**
    (live dest baseline 596 + **32/32** in
    `smartblur_test.dart`)
  - `bash tools/local_render_ai/smartblur_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Workdir under
    `STUDIO_P35_SMARTBLUR_E2E_DIR=/tmp/studio_p35_smartblur_verify`.
    Size 320×180, 48 frames, duration 2.000000 s on every
    applied and copy_source path.
    - Source SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`.
    - `smartblur_mild`: SHA
      `a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42`.
    - `smartblur_strong`: SHA
      `b23613ecfcc4c46532cb8519d95b68163351597555e7558cf9056fe2764a3395`.
    - `report_only` / empty-spec / `ls=0` / out-of-range:
      empty graph, copy_source, SHA equals source.
    - Bare / explicit-default control SHA
      `14604adc360d21fd3b54945fab175f9db8afbcdcaaefcd85e7fcfcb378daf64a`
      (Y0 MAD 2.220347); not a pass.
    - Contrasts: `gblur` SHA `ebd4d9c4…`, `dblur` SHA
      `ebc999fa…`, `avgblur` SHA `9b0d3fe5…`; none match
      locked mild/strong SHAs (`metrics_ok=1`).

- `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
  untouched. Public 87-task counts stay `0/62/12/13`.
  SQLite `user_version = 9`, frozen tests, and
  `remainingAcceptance` untouched. No Phase 35 ADR other
  than this 0542 was written in this commit (0546 remains
  reserved; 0543–0545 already exist). Teammate clone
  `/workspace/studio-p35-smartblur` was left untouched at
  `01cbfa2ab758ec44f97b014d6501bb25f183a46f`. Apad /
  colorhold / delivery-black-pad clones remain at their
  prior SHAs.
