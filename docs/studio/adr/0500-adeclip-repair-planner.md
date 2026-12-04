# ADR 0500 — Adeclip repair planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 26.04

## Context

Phase 26 is a capture-artifact repair and delivery-crop suite:
deinterlace, known-matte letterbox crop, video denoise, and
adeclip clipped-audio repair. Editors need a Web-safe planner
that, given a PCM window plus optional already-measured true
peak / clipping flags, emits a deterministic FFmpeg 7.1.5
`adeclip` graph for hard-limited / clipped dialogue and live
peaks without inventing detection timestamps, without using
`adeclick` / `acrossfade` / `afade` / `loudnorm` / `limiter`, and
without replacing 25.04 impulse declick, 24.04 editorial join
crossfade, dialogue cleanup, room-tone heal, ducking, loudness
conform, or dub/VO timing. The work belongs in
`packages/studio_audio_dsp/lib/src/adeclip/`. `declick/`,
`edit_join_smooth/`, `dialogue_cleanup/`, `room_tone/`,
`ducking/`, `loudness_conform/`, `dub_conform/`,
`silence_detect.dart`, `stems/`, and `voice_enhance/` were left
untouched. Isolated replay kept dest barrel order (ending in
`declick` after 25.04) and only appended
`export 'src/adeclip/adeclip.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals; caps use `(1 << 53) - 1`), must not claim a reserved
ADR number in the originating clone, and must not wire the
default workbench (reserved for 26.05).

## Decision

1. **`AdeclipPlanner`** accepts an `AdeclipInput` and an optional
   `AdeclipPreset` / `AdeclipPresetId`, and compiles an
   `AdeclipPlan` with an `AdeclipFilterSpec` and warnings.
   Compiled keys are emitted in this order: `window`, `overlap`,
   `arorder`, `threshold`, `hsize`, `method`. The output pad is
   always `ac_out` when a graph is present. The default graph
   never emits `adeclick`, `acrossfade`, `afade`, `loudnorm`, or
   `limiter`. When no measured true peak is given the planner
   still applies full-segment `adeclip` and warns
   `clip_peak_unmeasured`; it does not forge detection
   timestamps. The planner does not spawn FFmpeg, does not read
   the clock, and does not use a RNG.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=adeclip` help (`window`/`w` 10–100,
   default 55; `overlap`/`o` 50–95, default 75; `arorder`/`a`
   0–25, default 8; `threshold`/`t` 1–100, default 10;
   `hsize`/`n` 100–9999, default 1000; `method`/`m`
   `add`|`save`, default `add`):

   - `dialogue_soft` — window 55, overlap 75, arorder 8,
     threshold 8, hsize 1000, method `add`
   - `live_peak` — window 55, overlap 80, arorder 10,
     threshold 25, hsize 1000, method `add`
   - `music_transient_safe` — window 55, overlap 75, arorder 16,
     threshold 18, hsize 1000, method `add`
   - `report_only` — stored defaults 55 / 75 / 8 / 10 / 1000 /
     `add`; empty filter graph; PCM unchanged. Warnings:
     `report_only_no_repair`. Missing measured peaks also
     record `clip_peak_unmeasured`.

3. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only `export 'src/adeclip/adeclip.dart';` after
   `declick`. This module only **plans clipped-audio repair**;
   it does not replace impulse declick, join smoothing, dialogue
   cleanup, or loudness / limiter paths.

4. **`tools/local_render_ai/adeclip_e2e.sh`** (mode `100755`)
   synthesizes a 1.000 s / 48 kHz / 48000-sample 1000 Hz sine at
   amplitude 1.40 hard-clipped to ±0.85 (rail samples
   30000 / 48000 = 62.50%), plans `dialogue_soft` and
   `report_only`, composites both with real FFmpeg 7.1.5, and
   checks duration, sample count, rail-sample ratio, residual
   tone frequency, and bitwise identity of `report_only`.
   Temporary media lives under `/tmp/studio_p26_adeclip_e2e` or
   a unique `STUDIO_P26_ADECLIP_E2E_DIR` and is removed on exit.

## Consequences

- New `lib/src/adeclip/` sources and `test/adeclip_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p26-adeclip` @
  `bd67a5723ae8928909b51ef0c2a925d2ccac2d8c` onto dest HEAD
  `0133574cad2266fb5ef0d923e8019162529ce148` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count before
  replay was **345**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **355/355**
    (live dest baseline 345 + **10/10** in `adeclip_test.dart`)
  - `bash tools/local_render_ai/adeclip_e2e.sh` with a unique
    `STUDIO_P26_ADECLIP_E2E_DIR`: **E2E OK** on FFmpeg 7.1.5
    (`/usr/bin/ffmpeg`, `7.1.5-0+deb13u1`). The official script
    was not modified. Duration 1.000000 s / 48000 samples on
    both paths:
    - Hard-clipped input rail samples: 30000 (62.50%)
    - `dialogue_soft` filter
      `[0:a]adeclip=window=55.0:overlap=75.0:arorder=8.0:threshold=8.0:hsize=1000:method=add[ac_out]`
      (no `adeclick` / `acrossfade` / `afade` / `loudnorm` /
      `limiter`); after rail samples 1 (0.00%); residual peak
      frequency 1000.0 Hz; warning `clip_peak_unmeasured`
    - `report_only`: empty filter graph; PCM bitwise identical
      to the clipped input; warnings
      `clip_peak_unmeasured,report_only_no_repair`
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, public 87-task counts stay 0/62/12/13 (XD 0/8/1/1),
  LICENSE.core / SQLite `user_version` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `bd67a5723ae8928909b51ef0c2a925d2ccac2d8c`, unmodified, push
  URL DISABLED.
