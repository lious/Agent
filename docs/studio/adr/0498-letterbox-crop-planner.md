# ADR 0498 — Letterbox crop planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 26.02

## Context

Phase 26 is a capture-artifact repair and delivery-crop suite:
deinterlace, known-matte letterbox / pillarbox unwrap, video
denoise, and adeclip clipped-audio repair. Editors need a
Web-safe planner that, given caller-known crop geometry (pixel
rect, insets, or preset inset ratios × frame size), emits a
deterministic FFmpeg 7.1.5 `crop` (+ `setsar` / even-edge
formatting) graph that removes known letterbox / pillarbox
mattes for a delivery master without inventing `cropdetect`
results, without silently passing through an uncropped frame as
cropped, and without replacing Phase 25 `social_fit` (which
*adds* pads / blur fills / center crops for social targets).
The work belongs in
`packages/studio_interchange/lib/src/letterbox_crop/`.
`master_qc/`, `deliverable_matrix/`, `export_budget/`,
`privacy_blur/`, `render/`, `review/`, `roundtrip/`, `archive/`,
and `formats/` were left untouched. Isolated replay kept dest
barrel order (ending in `privacy_blur` after 25.02) and only
appended `export 'src/letterbox_crop/letterbox_crop.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 26.05).

## Decision

1. **`LetterboxCropPlanner`** accepts a `LetterboxCropRequest`
   (width / height / fps / duration, preset id, optional
   explicit crop rect or insets) and compiles a
   `LetterboxCropPlan` with applied geometry, issues, and a
   filter graph. The planner does not spawn FFmpeg, does not
   run `cropdetect`, does not invent black-bar detection boxes,
   does not read the clock, and does not use a RNG. Out-of-range
   insets are clamped; cropped width / height are forced to
   positive even values. Empty / full-frame / unusable geometry
   returns `ok=false` with
   `LetterboxCropIssueCode.insufficientCropGeometry` and an
   empty `filterGraph` — never a pass-through “already cropped”
   deliverable.

2. **Four catalogued presets** (default inset ratios × frame;
   filters verified against this machine’s FFmpeg 7.1.5):

   - `cinema_letterbox_unwrap` — top/bottom 0.125, left/right 0;
     `crop=w:h:x:y,setsar=1,format=yuv420p`
   - `pillarbox_unwrap` — left/right 0.125, top/bottom 0; same
     crop chain
   - `square_matte_unwrap` — left/right 0.21875 (16:9→square);
     same crop chain
   - `report_only` — echoes clamped geometry with an empty
     filter graph; does not change pixels

   On a 640×360 frame the default preset sizes are cinema
   640×270 @ y=45, pillar 480×360 @ x=80, square 360×360 @
   x=140.

3. **`studio_interchange.dart`** on dest keeps the existing
   order and appends only
   `export 'src/letterbox_crop/letterbox_crop.dart';` after
   `privacy_blur`. This module only **plans known-matte
   unwrap**; it does not replace social-fit render adaptation
   or Master QC / delivery-matrix analysis.

4. **`tools/local_render_ai/letterbox_crop_e2e.sh`** (mode
   `100755`) synthesizes known-matte 640×360 sources (no
   `cropdetect`), plans the four presets plus overflow-clamped
   and empty-geometry cases, composites with real FFmpeg
   7.1.5, and checks output size, duration, frame count, A/V
   offset, content MAD vs source content, and that black bars
   are gone. Temporary media lives under a `mktemp`
   `/tmp/studio_letterbox_crop_e2e.*` workdir and is removed
   on exit.

## Consequences

- New `lib/src/letterbox_crop/` sources and
  `test/letterbox_crop_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p26-letterbox-crop` @
  `f902cb2f29f0ddd0ab74db390877437001b4379f` onto dest HEAD
  `965c626f047d5b9e5fc613a091431aaef5fdd890` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **213**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **233/233**
    (live dest baseline 213 + **20/20** in
    `letterbox_crop_test.dart`)
  - `bash tools/local_render_ai/letterbox_crop_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). The official script was not modified.
    - `cinema_letterbox_unwrap`: 640×270, 8.000 s, 240 frames,
      A/V offset 0.000 s, content MAD **0.0000**; letterbox
      bars removed
    - `pillarbox_unwrap`: 480×360, 8.000 s, 240 frames, MAD
      **0.0000**; pillarbox bars removed
    - `square_matte_unwrap`: 360×360, 8.000 s, 240 frames
    - overflow clamped to positive even 640×300
      (`crop=640:300:0:30`)
    - `report_only`: ok with empty filter graph, echoed
      640×270; not rendered as cropped
    - empty geometry: `insufficientCropGeometry` (+
      `geometryNoOpFullFrame`), empty graph, not rendered
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, public 87-task counts stay 0/62/12/13 (XD 0/8/1/1),
  LICENSE.core / SQLite `user_version` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `f902cb2f29f0ddd0ab74db390877437001b4379f`, unmodified, push
  URL DISABLED.
