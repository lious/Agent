# ADR 0527 — Inverse-telecine planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 32.01

## Context

Phase 32 is a 2:3 inverse-telecine, delivery-fillborders,
chroma-NR, and aemphasis de-emphasis suite. Editors need a
Web-safe planner that, given a complete caller-declared
telecine pattern and field order, emits a deterministic
FFmpeg 7.1.5 `fieldmatch` + `decimate` graph that recovers
progressive 24 fps frames from a 2:3 telecine board, without
inventing field order, without substituting `detelecine`,
`bwdif`, or `yadif`, and without appending `fps=` / `setpts`
/ `minterpolate` after `decimate`. The work belongs in
`packages/studio_motion_fx/lib/src/inverse_telecine/`.
`deinterlace/`, `keystone_perspective/`, `expand_rotate/`,
`deskew_rotate/`, `social_fit/`, `edit_transitions/`,
`stabilization/`, `auto_reframe.dart`,
`platform_safe_zone.dart`, `delivery/`, `caption_burnin/`,
`delivery_bumpers/`, `chroma_key/`, `titles/`, `thumbnail/`,
`masking/`, `matting/`, `bookend_fade/`, `freeze_hold/`,
`camera/`, and `studio_prefab_assets` were left untouched.
Isolated replay kept dest barrel order (ending in
`keystone_perspective` after 31.01) and only appended
`export 'src/inverse_telecine/inverse_telecine.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 32.05). Dest had already moved to
`8f26ef405afac3a922300a9f21c3f65ac41e453c` (32.04 / ADR
0530, after 32.02 / ADR 0528) since the clone's unique
parent `c129671da1fcfbdbcb7d4c11ee90603dcc206de0` (Phase 32
plan); file contents were copied onto the current tip rather
than cherry-picking or fast-forwarding the clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) has three
traps that this increment must not treat as a pass:

- `fieldmatch` defaults to `order=auto`. Leaving `order`
  omitted, or writing `order=auto`, is not a declared-field-
  order planner. Applied graphs always write `order=tff` or
  `order=bff` explicitly and lock `mode=pc` (never silently
  relying on the default `pc_n`).
- `detelecine` can restore a 48-frame count from a 2:3
  60-frame board, but the recovered pixels are not
  bit-exact with the pre-telecine source, so it is neither
  the implementation nor an E2E stand-in.
- Appending `fps=24` after `decimate=cycle=5` drops a
  recovered 48-frame / 2.000 s stream to 47 frames. The
  planned graph therefore never appends `fps=`, `setpts`, or
  `minterpolate`. `bwdif` / `yadif` are deinterlace paths
  and stay 60 frames on the telecine board; they are not
  inverse telecine.

A missing complete declaration must not fall back to
`order=auto` or emit a graph. `report_only` must be an empty
graph that echoes the declared field order and `cycle=5`,
never a default `fieldmatch`.

## Decision

1. **`InverseTelecinePlanner`** accepts a request (or
   `planPreset`) and compiles an `InverseTelecinePlan`
   (schema `studio.inverseTelecine.v1`). The planner does
   not spawn FFmpeg, does not invent field-order detection,
   does not read the clock, and does not use a RNG. Locked
   applied options are explicit `order=tff` or `order=bff`,
   `mode=pc`, and `decimate=cycle=5`. Apply / export graphs
   append `format=yuv420p`, start at `[0:v]`, and end at
   `[vout]` (this pad is not a deinterlace pad name).
   Output width, height and duration stay equal to the
   pre-telecine source; output frame rate is 24 fps for
   applied 2:3 presets. A missing complete telecine /
   field-order declaration yields `insufficientIvtcSpec`
   (and a companion warning) plus an empty graph,
   `ok=false`. An illegal field-order token yields
   `invalidIvtcSpec` and an empty graph, `ok=false`. Neither
   path emits `order=auto`, an omitted `order`, `detelecine`,
   `bwdif`, `yadif`, `fps=`, `setpts`, `minterpolate`, or
   `enable=`. A legally declared but “wrong” field-order
   override still emits the caller-declared graph.
   `report_only` echoes the declared field order and
   `cycle=5`, emits an empty graph, stays `ok=true`, and
   records the warning `report_only_empty`.

2. **Catalogued presets**:

   - `ivtc_23_tff` — Dart export `ivtc23TffId`, wire id
     `ivtc_23_tff`. Locked export graph:
     `[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]`
   - `ivtc_23_bff` — Dart export `ivtc23BffId`, wire id
     `ivtc_23_bff`. Locked export graph:
     `[0:v]fieldmatch=order=bff:mode=pc,decimate=cycle=5,format=yuv420p[vout]`
   - `report_only` — Dart export
     `inverseTelecineReportOnlyId`, wire id still
     `report_only`; empty filter graph; echoes declared
     field order and `cycle=5`.

3. **`studio_motion_fx.dart`** on dest keeps the existing
   order and appends only
   `export 'src/inverse_telecine/inverse_telecine.dart';`
   after `keystone_perspective`. This module only **plans a
   caller-declared 2:3 inverse telecine**; it does not
   replace deinterlace, keystone-perspective, expand-rotate,
   or deskew-rotate, and it does not treat `detelecine` or
   `bwdif` as the implementation.

4. **`tools/local_render_ai/inverse_telecine_e2e.sh`**
   (mode `100755`) synthesizes a 320×180 / 24 fps / 2.000 s
   (48 frames) progressive `testsrc2` raw yuv420p source,
   wraps TFF and BFF 2:3 telecine boards
   (`telecine=first_field=top:pattern=23` and the BFF
   counterpart) at 30 fps / 60 frames, compiles the catalog
   and empty-spec graphs without launching FFmpeg from the
   planner, applies the graphs with `/usr/bin/ffmpeg` 7.1.5,
   and measures raw yuv420p SHA, frame count, size, frame
   rate and duration. Controls confirm `bwdif` stays at 60
   frames and `detelecine` may restore 48 frames but a
   different SHA, which is not a pass. Planned graphs are
   rejected if they contain `fps=`, `setpts`,
   `minterpolate`, `bwdif`, `yadif`, `detelecine`,
   `enable=`, or `order=auto`. Temporary media lives under a
   unique `mktemp` directory
   `/tmp/studio_inverse_telecine_e2e.XXXXXX` and is removed
   on exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/inverse_telecine/` sources and
  `test/inverse_telecine_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p32-inverse-telecine` @
  `ef972e271e00c8c1593dc5a844cc145ccb3971ea` onto dest HEAD
  `8f26ef405afac3a922300a9f21c3f65ac41e453c` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **494**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **524/524**
    (live dest baseline 494 + **30/30** in
    `inverse_telecine_test.dart`)
  - `bash tools/local_render_ai/inverse_telecine_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script not
    modified. Helpers used `python3`. Workdir
    `/tmp/studio_inverse_telecine_e2e.NOkPRf` (unique
    `mktemp`, cleaned on exit). Source raw yuv420p SHA
    `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`.
    Size 320×180, 48 frames, duration 2.000 s.
    TFF board (`telecine=first_field=top:pattern=23`):
    30 fps / 60 frames, SHA
    `6fdfb636b120d2113445581d4deab93bdabfc43836c32c464e1f49e903f3a467`.
    BFF board: 30 fps / 60 frames, SHA
    `a204dab0fa2a8b4bb7056a03bec6b20e653c8210dbb9c0dde041a79552f0a2cc`.
    - `ivtc_23_tff` and `ivtc_23_bff`: 320×180 / 24 fps /
      48 frames / 2.000 s; raw SHA bit-exact with the
      pre-telecine source
      (`0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`).
    - `report_only` and `empty_spec`: empty graphs; 60
      frames; SHA identical to the TFF board
      (`6fdfb636b120d2113445581d4deab93bdabfc43836c32c464e1f49e903f3a467`);
      not rendered as an “already IVTC’d” film.
      `empty_spec` `errorCode=insufficientIvtcSpec`,
      `ok=false`.
    - `bwdif` control: stays at 60 frames.
    - `detelecine` control: 48 frames, SHA
      `e73b5b61b8d6f2dc35e823c352de306caf6eff81eae9080fc1825d3a9a1e5995`,
      which differs from the source and is not a pass.
    - Planned graphs contain no `fps=24` (or any `fps=`).
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `detelecine` / `bwdif` / `yadif`
  implementation or E2E stand-in, no `order=auto` or omitted
  `order`, `mode=pc` written explicitly, no post-`decimate`
  `fps=` / `setpts` / `minterpolate`, no `enable=`, output
  pad `[vout]` does not reuse a deinterlace pad name,
  must-not-modify trees including `deinterlace/`,
  `keystone_perspective/` and `expand_rotate/` untouched,
  public 87-task counts stay 0/62/12/13 (XD 0/8/1/1),
  LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `ef972e271e00c8c1593dc5a844cc145ccb3971ea`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p32-chromanr` @
  `53ea74fa1691c19c7574593334b04b2471b49103`,
  `/workspace/studio-p32-aemphasis` @ `f8ab1ba5`, and
  `/workspace/studio-p32-delivery-fillborders` @ `9f08e9c2`
  were left untouched. No other Phase 32 increments were
  replayed in this commit, and 32.05 workbench assembly was
  not started. This commit writes only ADR 0527. ADR
  numbers 0529 and 0531 remain reserved and unwritten
  (0528 and 0530 already exist).
