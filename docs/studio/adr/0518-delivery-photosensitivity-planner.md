# ADR 0518 — Delivery photosensitivity planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 30.02

## Context

Phase 30 is an expand-rotate, photosensitivity, deblock, and
hiss-cleanup suite. Editors need a Web-safe planner that, given
frame size / frame rate / duration plus a caller-declared
`frames` / `threshold` / `skip` triple (or a catalogued preset),
emits a deterministic FFmpeg 7.1.5 `photosensitivity` graph for
delivery flash mitigation, without analyzing frames, inventing
flash detection, or issuing a “judged safe” verdict, and without
substituting `deflicker`, `tblend`, `tmix`, `eq`, `hqdn3d`, or
exposure reduction. `threshold` is “lower is stricter” on this
7.1.5 binary. `report_only` must be an empty graph, never
`bypass=1` (live 7.1.5 `bypass=1` is pixel-identical to the
source and would look like the filter had already run). A missing
legal frames/threshold/skip spec must return
`insufficientPhotosensitivitySpec` and an empty `filterGraph`,
and must not present the source as an already-suppressed master.
The work belongs in
`packages/studio_interchange/lib/src/delivery_photosensitivity/`.
`archive/`, `deliverable_matrix/`, `export_budget/`, `formats/`,
`keymap/`, `letterbox_crop/`, `master_qc/`, `model/`,
`privacy_blur/`, `render/`, `review/`, `roundtrip/`,
`delivery_watermark/`, `delivery_orientation/`, `delivery_flip/`,
and `studio_color_hdr` `deflicker/` were left untouched. Isolated
replay kept dest barrel order (ending in `delivery_flip` after
29.02) and only appended
`export 'src/delivery_photosensitivity/delivery_photosensitivity.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; integer ceilings
and the `threshold` upper bound use `(1 << 53) - 1`, never an
FLT_MAX int64 literal), must not claim a reserved ADR number in
the originating clone, and must not wire the default workbench
(reserved for 30.05). Dest had already moved past the clone's
unique parent `b527646ae13d4deae076101f1744f2efe8002fbb` through
30.04 / ADR 0520 (`466d82a`) and 30.01 / ADR 0517
(`3c34c89e58cc701b804c4ac883a3b40978c5b7c3`), so file contents
were copied onto the current tip rather than fast-forwarding the
clone SHA.

## Decision

1. **`DeliveryPhotosensitivityPlanner`** accepts a
   `DeliveryPhotosensitivityRequest` (and an optional already
   resolved `DeliveryPhotosensitivityPreset`) and compiles a
   `DeliveryPhotosensitivityPlan`. The planner does not spawn
   FFmpeg, does not analyze frames, does not invent flash
   detection, does not emit a safety judgement, does not read
   the clock, and does not use a RNG. Compiled
   `photosensitivity` keys are always written in this long-name
   order: `frames`, then `threshold`, then `skip`. The export
   graph appends `format=yuv420p` and ends at pad `vout`. The
   planner never writes timeline `enable=` expressions or
   `bypass`. `report_only` without a complete legal triple
   returns `ok=false`, `insufficientPhotosensitivitySpec`, and
   an empty graph. `report_only` with a legal triple returns
   `ok=true`, an empty graph, and an echoed clamped parameter
   plus source-size summary; it never emits `bypass=1`. Finite
   out-of-range parameters are clamped into the verified 7.1.5
   ranges (`frames` 2–240, `threshold` 0.1..(2^53 − 1),
   `skip` 1–1024) with issue
   `photosensitivityParametersClamped`. Parameters filled from
   a catalogued preset default are noted with
   `photosensitivityFromPresetDefaults`. Output width and
   height stay equal to the source; duration is unchanged.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=photosensitivity` (`frames`/`f` 2–240,
   default 30; `threshold`/`t` from 0.1 to the filter upper
   bound, default 1, **lower is stricter**; `skip` 1–1024,
   default 1; `bypass` boolean, default false). Locked applying
   graph shape:

   `[0:v]photosensitivity=frames=<n>:threshold=<t>:skip=<s>,format=yuv420p[vout]`

   - `photosens_standard` —
     `[0:v]photosensitivity=frames=30:threshold=1.0:skip=1,format=yuv420p[vout]`
   - `photosens_strict` —
     `[0:v]photosensitivity=frames=30:threshold=0.5:skip=1,format=yuv420p[vout]`
     (threshold 0.5 ≥ 0.1, taken from Phase 30 plan §2 live
     measurements, not an invented value)
   - `photosens_mild` —
     `[0:v]photosensitivity=frames=30:threshold=2.0:skip=1,format=yuv420p[vout]`
     (the plan omitted an exact mild number; a higher
     threshold is looser than standard and stays in range)
   - `report_only` — empty filter graph; never `bypass=1`

3. **`studio_interchange.dart`** on dest keeps the existing
   order and appends only
   `export 'src/delivery_photosensitivity/delivery_photosensitivity.dart';`
   after `delivery_flip`. This module only **plans a
   caller-declared delivery photosensitivity pass**; it does
   not replace `deflicker`, delivery flip, orientation,
   watermark, letterbox crop, or privacy blur.

4. **`tools/local_render_ai/delivery_photosensitivity_e2e.sh`**
   (mode `100755`) synthesizes a 320×180 / 24 fps / 2.000 s /
   48-frame near-black (Y=16) / near-white (Y=235) strobe,
   plans all four presets plus an empty-spec rejection, renders
   applying graphs with real FFmpeg 7.1.5 using raw yuv420p
   plus lossless ffv1 intermediates, and measures frame-to-frame
   luma-step average and peak versus the source. Temporary
   media lives under a `mktemp` directory
   `/tmp/studio_delivery_photosensitivity_e2e.XXXXXX` and is
   removed on exit. The official script was not modified for
   this replay.

## Consequences

- New `lib/src/delivery_photosensitivity/` sources and
  `test/delivery_photosensitivity_test.dart` contain no
  `dart:io` imports and no JS-unsafe int64-max literals (caps
  use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p30-photosensitivity` @
  `db687b3ad49b8d9f543b175e71d7bac46b1f3aaf` onto dest HEAD
  `3c34c89e58cc701b804c4ac883a3b40978c5b7c3` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_interchange` test count
  before replay was **284**:

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **301/301**
    (live dest baseline 284 + **17/17** in
    `delivery_photosensitivity_test.dart`)
  - `bash tools/local_render_ai/delivery_photosensitivity_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Intermediates are raw yuv420p + lossless ffv1. Source
    strobe 320×180 / 24 fps / 2.000000 s / 48 frames, Y=16 /
    Y=235, luma-step avg/peak **219.00000000 / 219.00000000**,
    YUV SHA
    `11121c62ed71d3540af79f2989f92650462282362d7b07ccdbf82c989857d7ca`.
    All applying outputs and the two empty-graph cases keep
    320×180 / 2.000000 s / 48 frames.
    - `photosens_mild`
      (`frames=30:threshold=2.0:skip=1`): step avg/peak
      **10.68085106 / 137.00000000**; pixels changed
    - `photosens_standard`
      (`frames=30:threshold=1.0:skip=1`): step avg/peak
      **5.27659574 / 68.00000000**; pixels changed
    - `photosens_strict`
      (`frames=30:threshold=0.5:skip=1`): step avg/peak
      **2.63829787 / 34.00000000**; pixels changed
    - Intensity order on remaining luma step (smaller is
      stricter): mild 10.68/137 > standard 5.28/68 >
      strict 2.64/34
    - `report_only`: empty graph (`copy_source` in the
      harness, not `bypass=1`); step still 219/219; pixel
      SHA identical to the source
    - empty spec: `ok=false`,
      `insufficientPhotosensitivitySpec`, empty graph; step
      still 219/219; pixel SHA identical to the source; not
      rendered as an already-suppressed master
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest
    tools/tests/test_s10_*guardrail*.py -q`: **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `deflicker` / `tblend` / `tmix` / `eq` /
  `hqdn3d` / exposure stand-ins, no `enable=` / `bypass=1`,
  no invented flash detection or “safe” verdict, must-not-
  modify trees including `delivery_flip/` and `deflicker/`
  untouched, public 87-task counts stay 0/62/12/13
  (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `db687b3ad49b8d9f543b175e71d7bac46b1f3aaf`, unmodified, push
  URL DISABLED. No other Phase 30 increments were replayed in
  this commit.
