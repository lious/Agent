# ADR 0522 — Keystone-perspective planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 31.01

## Context

Phase 31 is a keystone, delivery-delogo, colorspace-matrix, and
mains-hum suite. Editors need a Web-safe planner that, given
frame size / frame rate / duration plus a caller-supplied four
source corners (or a documented inset preset), emits a
deterministic FFmpeg 7.1.5 `perspective` graph that maps those
corners onto the output frame, without inventing corner, EXIF,
gravity or gyroscope detection, and without substituting
`rotate`, `deskew_rotate`, `transpose`, `pad`, `crop`,
`lenscorrection`, or titles `perspectiveDepth`. The work
belongs in
`packages/studio_motion_fx/lib/src/keystone_perspective/`.
`social_fit/`, `deinterlace/`, `edit_transitions/`,
`stabilization/`, `auto_reframe.dart`,
`platform_safe_zone.dart`, `delivery/`, `caption_burnin/`,
`delivery_bumpers/`, `chroma_key/`, `titles/`, `thumbnail/`,
`masking/`, `matting/`, `bookend_fade/`, `freeze_hold/`,
`deskew_rotate/`, `expand_rotate/`, `camera/`, and
`studio_prefab_assets` were left untouched. Isolated replay
kept dest barrel order (ending in `expand_rotate` after 30.01)
and only appended
`export 'src/keystone_perspective/keystone_perspective.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 31.05). Dest had already moved to
`c868d84d62ecd960dc4f495c653c30890e67e9f7` (31.03 / ADR 0524)
since the clone's unique parent
`057ead22fbc9ba575885059d1ee98556243f04c2` (Phase 31 plan);
file contents were copied onto the current tip rather than
fast-forwarding the clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) treats a
`perspective` identity spelled with last-pixel coordinates
(`W-1` / `H-1`, so `x3=639:y3=359` on a 640×360 plate) as a
real warp, not as identity. The output-frame corners must
therefore be expressed with the source width / height literals
`(0,0)`, `(width,0)`, `(0,height)`, `(width,height)`. A
missing legal quad must not silently fall back to an identity
`perspective`. `report_only` must be an empty graph, never a
default `perspective`.

## Decision

1. **`KeystonePerspectivePlanner`** accepts a request (or
   `planPreset`) and compiles a `KeystonePerspectivePlan`
   (schema version `1`). The planner does not spawn FFmpeg,
   does not invent corner / EXIF / gyro detection, does not
   read the clock, and does not use a RNG. Compiled
   `perspective` keys are always written in this order:
   `x0`, `y0`, `x1`, `y1`, `x2`, `y2`, `x3`, `y3`,
   `interpolation`, `sense`, `eval`. `sense` is locked to
   `source` and `eval` is locked to `init`. Interpolation
   defaults to `linear`; `cubic` is the only other accepted
   value. Apply / export graphs append `format=yuv420p`.
   Corner tokens are decimal numeric literals (whole values
   as integers, e.g. `16` not `16.0`); the planner never
   emits `W`, `H`, `W-1`, or `H-1` expressions. Output width,
   height, duration and frame rate stay equal to the source.
   A missing or incomplete legal quad yields
   `insufficientKeystoneSpec` (JSON `errorCode` is the Dart
   enum name; the companion warning wire id is
   `insufficient_keystone_spec`) and an empty graph,
   `ok=false`. A degenerate or self-intersecting (bow-tie)
   quad yields `invalidKeystoneSpec` and an empty graph,
   `ok=false`. Neither path emits a silent identity
   `perspective`. `report_only` echoes the frame and corners,
   emits an empty graph, stays `ok=true`, and records the
   warning `report_only_empty`.

2. **Four catalogued presets**, with documented 640×360
   corners; other even widths scale insets by `width/640`:

   - `keystone_mild` — `(0,0)`, `(640,0)`, `(16,360)`,
     `(624,360)` (bottom inset 16 px each side). Core:
     `perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:interpolation=linear:sense=source:eval=init`
   - `keystone_medium` — `(0,0)`, `(640,0)`, `(40,360)`,
     `(600,360)` (bottom inset 40 px). Core:
     `perspective=x0=0:y0=0:x1=640:y1=0:x2=40:y2=360:x3=600:y3=360:interpolation=linear:sense=source:eval=init`
   - `keystone_strong` — `(16,0)`, `(624,0)`, `(64,360)`,
     `(576,360)` (top 16 px + bottom 64 px). Core:
     `perspective=x0=16:y0=0:x1=624:y1=0:x2=64:y2=360:x3=576:y3=360:interpolation=linear:sense=source:eval=init`
   - `report_only` — Dart name
     `keystonePerspectiveReportOnlyId`, wire id still
     `report_only`; empty filter graph.

   An explicit identity override on 640×360 is spelled
   `x3=640:y3=360` (not 639/359):
   `perspective=x0=0:y0=0:x1=640:y1=0:x2=0:y2=360:x3=640:y3=360:interpolation=linear:sense=source:eval=init`.

3. **`studio_motion_fx.dart`** on dest keeps the existing
   order and appends only
   `export 'src/keystone_perspective/keystone_perspective.dart';`
   after `expand_rotate`. This module only **plans a
   caller-driven keystone `perspective`**; it does not
   replace deskew-rotate, expand-rotate, social-fit,
   stabilization, or titles perspective-depth.

4. **`tools/local_render_ai/keystone_perspective_e2e.sh`**
   (mode `100755`) synthesizes a 640×360 / 30 fps / 2.000 s
   (60 frames) asymmetric plate (red L-mark, blue UL / green
   UR squares, an orange patch at the documented mild
   bottom-left inset, and a moving top tick), compiles the
   catalog and identity / empty-spec graphs without launching
   FFmpeg from the planner, applies the graphs with
   `/usr/bin/ffmpeg` 7.1.5, and measures pixel SHA,
   duration, the mild orange-marker centroid, a destination
   pre-warp recovery MAD, and a W-1/H-1 identity warning.
   Temporary media lives under a unique `mktemp` directory
   `/tmp/studio_keystone_perspective_e2e.XXXXXX` and is
   removed on exit. The official script was not modified
   for this replay.

## Consequences

- New `lib/src/keystone_perspective/` sources and
  `test/keystone_perspective_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p31-keystone-perspective` @
  `a97c4ac79bcd3a4cf366fabd4b8e5460ffa2885a` onto dest HEAD
  `c868d84d62ecd960dc4f495c653c30890e67e9f7` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **464**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **494/494**
    (live dest baseline 464 + **30/30** in
    `keystone_perspective_test.dart`)
  - `bash tools/local_render_ai/keystone_perspective_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Helpers used `python3`. Workdir
    `/tmp/studio_keystone_perspective_e2e.ha224i` (unique
    `mktemp`, cleaned on exit). Raw RGB source SHA
    `6d2e9b14cab81639867aa6acd6a996bc72724f48d9c64eaaa6a61d9b9be8da3d`.
    Size 640×360, 60 frames, duration 2.000000 s, duration
    error 0 on every path.
    - `keystone_mild`: pixels changed; SHA
      `1ceac6638eeee52033a911e701cdf722984dbeeaf5ceb4d70eed042660407b3c`.
      Orange inset marker centroid moved from source
      `(15.5, 351.5)` to `(1.5757575757575757, 351.3939393939394)`
      (x ≈ 1.58), consistent with `sense=source`.
    - `keystone_medium`: pixels changed; SHA
      `e4401eaa73b1a5c293e6d14b27ad3dab9877c5065b7aa25d5c443b2a79a64de4`
    - `keystone_strong`: pixels changed; SHA
      `3a3eb65dae72d67d5fcdc8b6cb7a72139219a0c589acaae190869d726670dd34`
    - Inverse (destination pre-warp then planned mild
      correction) interior 16 px MAD **0.193317** (tolerance
      0.50), better than the wrong-sense path MAD
      **3.974567**.
    - `report_only` and `empty_spec`: empty graphs; pixel
      SHA identical to the source. `empty_spec`
      `errorCode=insufficientKeystoneSpec`, `ok=false`;
      not rendered as a “corrected” film.
    - Explicit identity with `x3=640:y3=360`: pixel SHA
      identical to the source.
    - W-1/H-1 identity warning (`x3=639:y3=359`): SHA
      `37854ee210e9049d01b53bcca4ca17b0edfa486a5df4e2510315a9a081d001da`
      differs from the source; mean Δ=0.198733, max Δ=127;
      not treated as a pass.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `rotate` / `deskew_rotate` / `transpose` /
  `pad` / `crop` / `lenscorrection` / titles
  `perspectiveDepth` stand-ins, no invented corner / EXIF /
  gyro detection, no default identity `perspective` on a
  missing quad, `report_only` is an empty graph, identity
  corners locked to W/H literals (not W-1/H-1), must-not-
  modify trees including `expand_rotate/` and
  `deskew_rotate/` untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `a97c4ac79bcd3a4cf366fabd4b8e5460ffa2885a`, unmodified,
  push URL DISABLED. No other Phase 31 increments were
  replayed in this commit, and 31.05 workbench assembly was
  not started. ADR numbers 0523, 0525, and 0526 remain
  reserved and unwritten.
