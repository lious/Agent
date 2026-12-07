# ADR 0543 — Delivery black-pad planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 35.02

## Context

Phase 35 is an edge-preserving soft-blur, delivery black
duration-pad, selective color-hold, and program audio silence-pad
suite. Editors need a Web-safe planner that, given a
caller-declared positive `stop_duration` (or a catalogued pad
preset), emits a deterministic FFmpeg 7.1.5
`tpad=stop_mode=add:stop_duration=…:color=…` graph that pads
the program tail with solid-color frames, without inventing a
duration, without substituting Phase 28 freeze-hold
`tpad` **clone**, and without emitting `loop` or `fade`. The
work belongs in
`packages/studio_interchange/lib/src/delivery_black_pad/`.
`archive/`, `deliverable_matrix/`, `export_budget/`,
`formats/`, `keymap/`, `letterbox_crop/`, `master_qc/`,
`model/`, `privacy_blur/`, `render/` (including
`ai_pipeline_render_compiler.dart`), `review/`,
`roundtrip/`, `delivery_watermark/`,
`delivery_orientation/`, `delivery_flip/`,
`delivery_photosensitivity/`, `delivery_delogo/`,
`delivery_fillborders/`, `delivery_scale/`, and
`delivery_crop/` were left untouched.
`packages/studio_motion_fx/lib/src/freeze_hold/` was not
modified. Isolated replay kept dest barrel order (ending in
`delivery_crop` after 34.02) and only appended
`export 'src/delivery_black_pad/delivery_black_pad.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 35.05). Dest had already moved
through 35.03 / ADR 0544 to
`634aa7e019ee03146046f84334455a3f79164ff2` since the
clone's unique parent
`56ad24c829a9fe8f9b548cda92bd2e1a006d2348` (Phase 35
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `e5d9a27b2db2c8f11404973c15e418581fc82327`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) has traps
that this increment must not treat as a pass:

- Bare `tpad` and `tpad=stop_mode=add:stop_duration=0:color=black`
  are bit-exact identity with the 320×180 / 48-frame source
  (SHA
  `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`).
  Those graphs must never be emitted as a successful
  applied path and must never be used as `report_only`.
- Applied graphs must always write
  `stop_mode=add`, a positive `stop_duration`, and
  `color`, then append `format=yuv420p`, with pad `vout`.
  The planner never emits `enable=`, `start_mode`,
  `start_duration`, a bare `tpad`, or `stop_mode=clone`.
- Contrast `tpad=stop_mode=clone:stop_duration=1` on the
  same 2.000 s plate yields SHA
  `65c611f87600324b516653dcb33e765a806901b56e623930d90cec896302252a`
  with trailing-frame Y mean ≈ 121.93519097 (cloned last
  frame). That is **not** limited-range black (Y≡16 /
  U=V≡128) and must not count as a black-pad pass.
  `FreezeHoldPadMode` in `freeze_hold` only accepts
  `clone`; this planner only accepts `add`.

A missing pad duration or `stop_duration=0` yields
`insufficientBlackPadSpec` and an empty graph. A negative
or non-finite duration, or any attempt to emit
`stop_mode=clone` / non-`add`, yields
`invalidBlackPadSpec` and an empty graph; values are not
clamped. Catalog defaults may also surface
`blackPadFromPresetDefaults` alongside a successful plan.
Isolated state keys are `deliveryBlackPad*` /
`p35-tpad-*`, not `freezeHold*`, `deliveryCrop*`, or
`deliveryScale*` keys. The workbench default is
`pad_black_1s`. Acceptance measures raw Y, U, and V
planes (not decoder-expanded RGB), frame counts, and
duration with 0.000000 s error on the official probe.

`report_only` must be an empty graph that echoes the
declared stop duration / color and source duration, never
a default or bare `tpad`.

## Decision

1. **`DeliveryBlackPadPlanner`** accepts a request (or
   `planPreset`) and compiles a `DeliveryBlackPadPlan`
   (schema `studio.deliveryBlackPad.v1`). The planner does
   not spawn FFmpeg, does not invent a pad duration, does
   not read the clock, and does not use a RNG. Catalog
   applied graphs write every locked key in order
   `stop_mode`, `stop_duration`, `color`, include
   `[0:v]` / `[vout]`, and append `format=yuv420p`. The
   planner never emits `enable=`, `start_mode`,
   `start_duration`, a bare `tpad`, or `stop_mode=clone`.
   A missing or zero duration yields
   `insufficientBlackPadSpec` and an empty graph. A
   negative / non-finite duration or non-`add` stop mode
   yields `invalidBlackPadSpec` and an empty graph;
   values are not clamped. `report_only` echoes the
   declared parameters and source duration and emits an
   empty graph.

2. **Two catalogued applied presets plus `report_only`.**
   Locked applied graphs always write `stop_mode=add` and
   trailing `format=yuv420p`. Workbench default is
   `pad_black_1s`.

   - `pad_black_1s` —
     `[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`
     → 72 frames / 3.000000 s on the 2.000 s plate
   - `pad_black_2s` —
     `[0:v]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]`
     → 96 frames / 4.000000 s on the 2.000 s plate
   - `report_only` — empty filter graph; echoes the
     declared stop duration / color and source duration

3. **`studio_interchange.dart`** on dest keeps the
   existing order and appends only
   `export 'src/delivery_black_pad/delivery_black_pad.dart';`
   after `delivery_crop`. This module only **plans a
   caller-declared black duration pad**; it does not
   replace `delivery_crop/`, `delivery_scale/`,
   `delivery_fillborders/`, or `freeze_hold`, and it does
   not emit clone holds.

4. **`tools/local_render_ai/delivery_black_pad_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `testsrc2` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw
   `yuv420p`, compiles the catalog graphs without
   launching FFmpeg from the planner, applies the graphs
   with `/usr/bin/ffmpeg` 7.1.5, and measures frame
   counts, duration, head-48 bit identity, and tail Y/U/V
   statistics on raw planes. Bare `tpad`,
   `stop_duration=0`, and `stop_mode=clone:stop_duration=1`
   on the same plate are recorded as contrasts / traps,
   not a pass. Temporary media lives under a unique
   directory (or
   `STUDIO_P35_DELIVERY_BLACK_PAD_E2E_DIR` when set) and
   is removed on exit. The official script was not
   modified for this replay.

## Consequences

- New `lib/src/delivery_black_pad/` sources and
  `test/delivery_black_pad_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire delivery black pad into the
  default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p35-delivery-black-pad` @
  `e5d9a27b2db2c8f11404973c15e418581fc82327` onto dest HEAD
  `634aa7e019ee03146046f84334455a3f79164ff2` in
  `/workspace/agent-foundation-20261125` (2026-12-07,
  Asia/Shanghai). Live dest `studio_interchange` test
  count before replay was **403**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **422/422**
    (live dest baseline 403 + **19/19** in
    `delivery_black_pad_test.dart`)
  - `bash tools/local_render_ai/delivery_black_pad_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Workdir under
    `STUDIO_P35_DELIVERY_BLACK_PAD_E2E_DIR=/tmp/studio_p35_delivery_black_pad_verify`.
    Measurements are on raw `yuv420p` planes (ffv1 probe
    for duration). Duration error 0.000000 s on every
    path.
    - Source: 320×180 / 24 fps / 48 frames / 2.000000 s,
      SHA
      `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`
      (4147200 bytes).
    - `pad_black_1s`: 72 frames / 3.000000 s, SHA
      `b5d59daf968efdaf03ee2842be9e3e942372ece15d7b3366fc988e63e07d1649`
      (6220800 bytes); first 48 frames bit-identical to
      source; tail 24 frames Y mean/min/max=16,
      U/V mean=128.
    - `pad_black_2s`: 96 frames / 4.000000 s, SHA
      `ed160e37e14527e4f3f634ab0d47690d06774e05df3b67e93b5208a9df9e2829`
      (8294400 bytes); first 48 frames bit-identical to
      source; tail 48 frames Y≡16, U/V=128.
    - `report_only` / empty / zero / negative / clone
      request: empty graph, copy_source, SHA equals
      source.
    - Identity traps: bare `tpad` and
      `stop_duration=0` SHA equals source
      (`bare_tpad_identity_ok=1`,
      `zero_tpad_identity_ok=1`) — not pass proofs.
    - Clone contrast
      `tpad=stop_mode=clone:stop_duration=1`: SHA
      `65c611f87600324b516653dcb33e765a806901b56e623930d90cec896302252a`,
      tail Y mean 121.93519097; not black
      (`clone_contrast_not_black_ok=1`); ≠
      `pad_black_1s` SHA.

- `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
  untouched. Public 87-task counts stay `0/62/12/13`.
  SQLite `user_version = 9`, frozen tests, and
  `remainingAcceptance` untouched. No Phase 35 ADR other
  than this 0543 was written in this commit (0542 / 0545 /
  0546 remain reserved; 0544 already exists). Teammate
  clone `/workspace/studio-p35-delivery-black-pad` was
  left untouched at
  `e5d9a27b2db2c8f11404973c15e418581fc82327`. Colorhold
  clone remains
  `ee19c2cfa0c421847b67c8a40820a4a22a2df362`.
