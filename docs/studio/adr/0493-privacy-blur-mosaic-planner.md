# ADR 0493 — Privacy blur / mosaic planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 25.02

## Context

Phase 25 is a social-fit and footage-repair suite: social-frame
adaptation, region privacy blur / mosaic, temporal deflicker, and
impulse declick. Editors need a Web-safe planner that, given
caller-provided rectangles and time windows (normalized or
pixel), emits a deterministic FFmpeg 7.1.5 cover graph (`crop` +
`boxblur` or `geq` + `overlay` + `enable`) without detecting or
inventing faces, license plates, or any other boxes, and without
silently passing uncovered source through as if it were covered.
The work belongs in
`packages/studio_interchange/lib/src/privacy_blur/`.
`master_qc/`, `deliverable_matrix/`, `export_budget/`, `render/`,
`review/`, `roundtrip/`, `archive/`, and `formats/` were left
untouched. Isolated replay kept dest barrel order (ending in
`deliverable_matrix` after a pre-existing blank line) and only
appended `export 'src/privacy_blur/privacy_blur.dart';` (no extra
blank line, no reshuffle). The increment must stay Web-safe (no
`dart:io`, no dart2js-unsupported 64-bit integer literals; caps
use `(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 25.05).

## Decision

1. **`PrivacyBlurPlanner`** accepts a `PrivacyBlurRequest` of
   caller-provided `PrivacyBlurRegion`s and compiles a
   `PrivacyBlurPlan`. There is no detector; empty regions, or
   regions that all clamp to unusable, return `ok=false` with
   `insufficientPrivacyRegions` and an empty `filterGraph`. The
   planner never invents boxes and never emits a pass-through
   graph that would look like a covered export. It does not spawn
   FFmpeg, does not read the clock, and does not use a RNG.

2. **Four catalogued presets.** Filter names were checked against
   this machine's FFmpeg 7.1.5 `ffmpeg -h filter=boxblur` / `geq`
   / `crop` / `overlay` help. Numeric defaults are not in the
   Phase 25 plan document; the values below keep the four grades
   distinguishable inside conservative FFmpeg ranges:

   - `boxblur_soft` — `crop` + `boxblur` (`lr/lp/cr/cp`) +
     `overlay` + `enable`; radius 8, power 1
   - `boxblur_heavy` — same chain; radius 24, power 3
   - `pixel_mosaic` — `crop` + `geq` (`r/g/b`,
     `interpolation=nearest`) + `overlay` + `enable`; 16 px
     blocks
   - `solid_bar` — `crop` + constant RGB `geq` + `overlay` +
     `enable`; `#101010` (16,16,16)

   Out-of-frame rectangles are clamped to the canvas with no
   negative size (`regionClamped`); inverted width/height is
   normalized first (`regionInverted`); fully off-canvas or
   zero-area regions are dropped (`regionDroppedEmpty`). Time
   windows clamp to `[0, duration]` (`timeWindowClamped`);
   inverted start/end are swapped first (`timeWindowInverted`);
   a window that clamps to empty is dropped
   (`timeWindowDroppedEmpty`). Radius and mosaic block size may
   be clamped (`boxblurRadiusClamped`, `mosaicBlockClamped`). A
   1 px region that cannot host a non-zero `boxblur` radius is
   dropped so the plan cannot fake cover.

3. **`studio_interchange.dart`** on dest keeps the existing order
   and appends only
   `export 'src/privacy_blur/privacy_blur.dart';` after
   `deliverable_matrix`. This module only **plans privacy cover**;
   it does not detect objects and does not replace QC, budget, or
   deliverable-matrix paths.

4. **`tools/local_render_ai/privacy_blur_e2e.sh`** (mode
   `100755`) synthesizes an 8.000 s / 30 fps / 640×360 clip
   (240 frames) with a checker privacy box at `80,60 192x128`
   visible from 2.000–6.000 s and a green control patch at
   `400,200 80x80`, plans and applies the four presets plus an
   overflow-clamp case with real FFmpeg 7.1.5, and rejects an
   empty-region request without rendering a “covered” file.
   Temporary media lives under a unique
   `/tmp/studio_privacy_blur_e2e.XXXXXX` workdir and is removed
   on exit.

## Consequences

- New `lib/src/privacy_blur/` sources and
  `test/privacy_blur_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p25-privacy-blur` @
  `8d6e3eb8207f8b3c3f660a5dad8cd9f124cbd3b9` onto dest HEAD
  `9fb3dcdee8410e855dee4b0ba82312e2e388094a` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **193**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **213/213**
    (live dest baseline 193 + **20/20** in
    `privacy_blur_test.dart`)
  - `bash tools/local_render_ai/privacy_blur_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`, `7.1.5-0+deb13u1`).
    Duration error 0.000000 s and A/V delta 0.0 s on every
    rendered path (8.000 s / 240 frames). Outside the window
    (t=0.5 s / 7.0 s) the box, control patch, and background
    all have MAD=0 / max_delta=0 versus source. Inside the
    window (t=4.0 s) the box is covered and the control patch /
    background stay MAD=0:
    - `boxblur_soft`: inside MAD=58.261, variance 4985.61→6.55
    - `boxblur_heavy`: inside MAD=58.303, variance →0.37
    - `pixel_mosaic`: inside MAD=58.812, unique colors 6→4
    - `solid_bar`: inside MAD=75.000, mean RGB (16,16,16),
      variance 0.000
    - Overflow `(-40,-20,200,160)` clamps to `0,0 160x140` (no
      negative size); in-window solid bar mean (16,16,16);
      outside the clamped box MAD=0
    - Empty regions: `insufficientPrivacyRegions`, empty
      filter graph, no “covered” render
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `deliverable_matrix`
  then `privacy_blur` in that order.
