# ADR 0495 — Impulse declick planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 25.04

## Context

Phase 25 is a social-fit and footage-repair suite: social-frame
adaptation, region privacy blur / mosaic, temporal deflicker, and
impulse declick. Editors need a Web-safe planner that, given a
PCM window plus optional already-located impulse points, emits a
deterministic FFmpeg 7.1.5 `adeclick` graph for short impulsive
clicks without inventing detection timestamps, without using
`adeclip` / `acrossfade` / `afade`, and without replacing 22.01
room-tone heal, ducking, dialogue cleanup, loudness conform,
dub/VO timing, or 24.04 editorial join crossfade. The work
belongs in `packages/studio_audio_dsp/lib/src/declick/`.
`edit_join_smooth/`, `dialogue_cleanup/`, `room_tone/`,
`ducking/`, `loudness_conform/`, `dub_conform/`,
`silence_detect.dart`, `stems/`, and `voice_enhance/` were left
untouched. Isolated replay kept dest barrel order (ending in
`edit_join_smooth` after 24.04) and only appended
`export 'src/declick/declick.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals; caps use `(1 << 53) - 1`), must not claim a reserved
ADR number in the originating clone, and must not wire the
default workbench (reserved for 25.05).

## Decision

1. **`DeclickPlanner`** accepts a `DeclickInput` and an optional
   `DeclickPreset` / `DeclickPresetId`, and compiles a
   `DeclickPlan` with a `DeclickFilterSpec`, reported impulses,
   and warnings. Compiled keys are emitted in this order:
   `window`, `overlap`, `arorder`, `threshold`, `burst`,
   `method`. A timeline `enable` is appended only when the caller
   already supplied impulse points. The default graph never emits
   `adeclip`, `acrossfade`, or `afade`. When no impulse points
   are given the planner applies full-segment `adeclick` and
   warns `impulse_points_unspecified`; it does not forge
   detection timestamps. The planner does not spawn FFmpeg, does
   not read the clock, and does not use a RNG.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=adeclick` help (`window`/`w` 10–100 ms,
   default 55; `overlap`/`o` 50–95, default 75; `arorder`/`a`
   0–25, default 2; `threshold`/`t` 1–100, default 2;
   `burst`/`b` 0–10, default 2; `method`/`m` `add`|`save`,
   default `add`; timeline `enable` is supported):

   - `dialogue_pops` — window 40, overlap 75, arorder 4,
     threshold 3, burst 2, method `add`, scope half-window
     100 ms
   - `jump_edit_ticks` — window 10 (in-shot ticks, not a
     cut-point crossfade), overlap 75, arorder 8, threshold 2,
     burst 1, method `add`, scope half-window 50 ms
   - `vinyl_crackle` — window 25, overlap 85, arorder 10,
     threshold 1, burst 6, method `add`, scope half-window 80 ms
   - `report_only` — stored defaults 55 / 75 / 2 / 2 / 2 /
     `add`; empty filter graph; PCM unchanged. Warnings:
     `report_only_no_repair`. Missing supplied peaks record
     `impulse_peak_unmeasured`. A scope that would run past a
     media edge records `impulse_scope_clamped_to_media_edge`.

3. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only `export 'src/declick/declick.dart';` after
   `edit_join_smooth`. This module only **plans impulse
   declick**; it does not replace 24.04 join smoothing or other
   DSP paths.

4. **`tools/local_render_ai/declick_e2e.sh`** (mode `100755`)
   synthesizes a 1.000 s / 48 kHz / 48000-sample 1000 Hz sine at
   amplitude 0.20 with impulses at 0.25 / 0.50 / 0.75 s, plans
   `dialogue_pops` and `report_only`, composites both with real
   FFmpeg 7.1.5, and checks duration, sample count, impulse
   peaks, residual tone frequency, and bitwise identity of
   `report_only`. Temporary media lives under
   `/tmp/studio_p25_declick_e2e` or a unique
   `STUDIO_P25_DECLICK_E2E_DIR` and is removed on exit.

## Consequences

- New `lib/src/declick/` sources and `test/declick_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p25-declick` @
  `febc1fab13b67b6a1f5b8733f615e8dcf9ea3ca9` onto dest HEAD
  `296b351386d81ab16526ee3bd2c19ca0cdc23b32` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count before
  replay was **334**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **345/345**
    (live dest baseline 334 + **11/11** in `declick_test.dart`)
  - `bash tools/local_render_ai/declick_e2e.sh` with a unique
    `STUDIO_P25_DECLICK_E2E_DIR`: **E2E OK** on FFmpeg 7.1.5
    (`/usr/bin/ffmpeg`, `7.1.5-0+deb13u1`). The official script
    was not modified. Duration 1.000000 s / 48000 samples on
    both paths:
    - Clicked input peaks at 0.25 / 0.50 / 0.75 s: 0.950011
    - `dialogue_pops` filter
      `[0:a]adeclick=window=40.0:overlap=75.0:arorder=4.0:threshold=3.0:burst=2.0:method=add[dc_out]`
      (no `adeclip` / `acrossfade` / `afade`); after peaks
      0.199988 (summary 0.950 → 0.200); residual peak
      frequency 1000.0 Hz; warning
      `impulse_points_unspecified`
    - `report_only`: empty filter graph; PCM bitwise identical
      to the clicked input; warnings
      `impulse_points_unspecified,report_only_no_repair,impulse_peak_unmeasured`
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `edit_join_smooth` then
  `declick` in that order.
