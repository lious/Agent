# ADR 0497 — Deinterlace planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 26.01

## Context

Phase 26 is a capture-artifact repair and delivery-crop suite:
deinterlace, known-matte letterbox crop, video denoise, and
adeclip clipped-audio repair. Editors need a Web-safe planner
that, given frame geometry plus a caller-declared field order /
interlaced flag, emits a deterministic FFmpeg 7.1.5 `bwdif` or
`yadif` graph without inventing field-order detection timestamps,
without substituting blur or denoise, and without replacing
social-fit render adaptation, editorial xfade, stabilization, or
auto-reframe. The work belongs in
`packages/studio_motion_fx/lib/src/deinterlace/`. `social_fit/`,
`edit_transitions/`, `stabilization/`, `auto_reframe.dart`,
`platform_safe_zone.dart`, `delivery/`, `caption_burnin/`,
`delivery_bumpers/`, `chroma_key/`, `titles/`, `thumbnail/`,
`masking/`, `matting/`, and prefab assets were left untouched.
Isolated replay kept dest barrel order (ending in `social_fit`
after 25.01) and only appended
`export 'src/deinterlace/deinterlace.dart';`. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for 26.05).

## Decision

1. **`DeinterlacePlanner`** accepts a `DeinterlaceRequest` and
   compiles a `DeinterlacePlan` with export / preview graphs.
   Built-in repair presets prefer `bwdif` and `send_frame` so
   duration and frame rate are preserved. The planner does not
   spawn FFmpeg, does not invent field-order detection
   timestamps, does not read the clock, and does not use a RNG.
   Undeclared interlaced input on a repair preset still emits
   the filter but warns `interlaced_undeclared`. `report_only`
   (and progressive / undeclared report paths) emit an empty
   graph and leave pixels unchanged.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=bwdif` / `-h filter=yadif`:

   - `broadcast_tff` —
     `bwdif=mode=send_frame:parity=tff:deint=all`
   - `broadcast_bff` —
     `bwdif=mode=send_frame:parity=bff:deint=all`
   - `archival_yadif` —
     `yadif=mode=send_frame:parity=auto:deint=all`
   - `report_only` — empty filter graph; pixels unchanged

3. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only `export 'src/deinterlace/deinterlace.dart';`
   after `social_fit`. This module only **plans deinterlace**;
   it does not replace social-fit, xfade, or stabilization.

4. **`tools/local_render_ai/deinterlace_e2e.sh`** (mode
   `100755`) synthesizes a 320×240 / 30 fps / 2.000 s TFF
   interlaced comb plate via `tinterlace=interleave_top`, plans
   and composites all four presets with real FFmpeg 7.1.5, and
   measures size / duration preservation, comb-min ratio, field
   merge, and `report_only` pixel SHA identity. Temporary media
   lives under a `mktemp` `/tmp/studio_deinterlace_e2e.*`
   workdir and is removed on exit.

## Consequences

- New `lib/src/deinterlace/` sources and
  `test/deinterlace_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p26-deinterlace` @
  `6654d7367f7d7e69b6e30306ffc567347503215e` onto dest HEAD
  `019d0e76bed4fbc941c921b14336abc2e681eab8` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **327**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **351/351**
    (live dest baseline 327 + **24/24** in
    `deinterlace_test.dart`)
  - `bash tools/local_render_ai/deinterlace_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). The official script was not modified.
    Source comb mean/min ≈ 189.333; source RGB SHA
    `e9b3eacbbfc65ef46736231d89a60e9b075b455e8a70966af9b017213e6dc979`;
    size 320×240 and duration 2.000 s preserved on every path:
    - `broadcast_tff`:
      `bwdif=mode=send_frame:parity=tff:deint=all`;
      comb_min_ratio **0.025**; merged_frames=1;
      field_merge_ok
    - `broadcast_bff`: same comb_min_ratio **0.025**;
      merged_frames=1
    - `archival_yadif`:
      `yadif=mode=send_frame:parity=auto:deint=all`;
      comb_min/mean_ratio ≈ **0.008333**; merged_frames=60
    - `report_only`: empty graph; RGB SHA identical to source;
      `pixels_unchanged=1`
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no blur/denoise stand-ins, public 87-task counts
  stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core / SQLite
  `user_version` / frozen tests / `pubspec.yaml` untouched.
  Source clone left at
  `6654d7367f7d7e69b6e30306ffc567347503215e`, unmodified, push
  URL DISABLED.
