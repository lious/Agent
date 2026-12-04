# ADR 0482 — Dub / VO timing conform planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 23.01

## Context

Phase 23 is a delivery and live-cut suite: VO/narration timing
alignment, speaker-energy multicam auto-switch, auto chapter
suggestions, and slate / lower-third / end-card packaging. Editors
need a Web-safe planner that, given an already-measured dub or
voice-over duration (or already-provided cue windows) and a
picture or caption target window, emits a deterministic FFmpeg
`atempo` chain that prefers end-of-sentence landings. The planner
must not invent ASR or word-level timestamps when those inputs
are missing, and must not silently trim dialogue when the
required rate is outside a preset's legal range. The work belongs
in `packages/studio_audio_dsp/lib/src/dub_conform/`.
`loudness_conform/`, `room_tone/`, `dialogue_cleanup/`,
`caption_translator`, and `localization/` were left untouched.
Because dest already exported `dialogue_cleanup`,
`loudness_conform`, and `room_tone` from Phase 18–22, isolated
replay kept those exports in dest order and only appended
`export 'src/dub_conform/dub_conform.dart';`. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for a later assembly increment).

## Decision

1. **`DubConformPreset` / `DubConformPresetId`** catalogue four
   presets. All four set `preferLandingPoints: true` so segmented
   cues keep later sentence / cue landings instead of applying
   one global rate:

   - `interview_vo` — rate 0.80–1.25, 50 ms duration tolerance
   - `documentary_narration` — rate 0.85–1.20, 40 ms tolerance
   - `drama_lip_sync_safe` — rate 0.92–1.08, 20 ms tolerance
   - `podcast_insert` — rate 0.75–1.35, 80 ms tolerance

2. **`DubConformPlanner`** aligns a measured dub duration or
   provided cue windows to a picture/caption target window. It
   refuses to invent ASR or word-level timings: missing measured
   or target durations yield `missing_measured_duration` /
   `missing_target_duration` (or incomplete-cue equivalents) and
   no conform filter. When the required rate exceeds the preset
   limits the planner clamps, emits `rate_exceeds_limits` (and
   `landing_missed` when the landing cannot be held), and records
   residual slack (`remainderSec`) instead of silently trimming
   dialogue. Plans round-trip through key-sorted canonical JSON.
   The planner does not spawn FFmpeg and does not import
   `dart:io`.

3. **`DubConformAtempo`** compiles a portable FFmpeg 7.1.5
   single-stage `atempo` window of 0.5–2.0 even though this host
   documents `tempo` as 0.5–100. Rates outside that portable
   window are split into in-range stages whose product equals the
   requested rate (for example `0.25` → `atempo=0.5,atempo=0.5`
   and `4.0` → `atempo=2.0,atempo=2.0`). A rate of `1.0` compiles
   to `anull`.

4. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only
   `export 'src/dub_conform/dub_conform.dart';`
   after `dialogue_cleanup`, `loudness_conform`, and `room_tone`.
   This module only **plans timing conform**; it does not replace
   18.01 / 21.01 loudness conform, 22.01 room-tone heal, or
   dialogue cleanup.

5. **`tools/local_render_ai/dub_conform_e2e.sh`** (mode `100755`)
   synthesizes a 5.000 s / 48 kHz / 240000-sample 1000 Hz mono
   VO bed, plans `interview_vo` and `drama_lip_sync_safe` against
   a 4.000 s picture window, composites both graphs with real
   FFmpeg 7.1.5, and checks duration, residual slack, warnings,
   and that pitch stays at 1000 Hz (time-stretch, not resample).
   Temporary media lives only under a `/tmp` workdir and is
   removed on exit.

## Consequences

- New `lib/src/dub_conform/` sources and
  `test/dub_conform_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p23-dub-conform` @
  `b8c6ac273e7fad279007978aba9159cafe6d7094` onto dest HEAD
  `6b2ec07e954073c7f711b9e27216da95c6022975` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **318/318**
    (post-22.01 room-tone baseline 301 + **17/17** in
    `dub_conform_test.dart`)
  - `bash tools/local_render_ai/dub_conform_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5. Input 5.000 s / 240000 samples at 1000 Hz
    into a 4.000 s window:
    - `interview_vo`: required/applied rate 1.25, filter
      `atempo=1.25`, no warnings, measured 4.001000 s
      (expected 4.000000 s, error 0.001000 s, tolerance
      0.050000 s), 192048 samples, pitch winner 1000.0 Hz
    - `drama_lip_sync_safe`: required 1.25 clamped to 1.08,
      filter `atempo=1.08`, warnings
      `rate_exceeds_limits,landing_missed`, measured
      4.629313 s (expected 4.629630 s, error 0.000317 s,
      tolerance 0.020000 s), remainder 0.62962963 s, 222207
      samples, **not cropped to 4.000 s**, pitch winner
      1000.0 Hz
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `dialogue_cleanup`,
  `loudness_conform`, `room_tone`, and `dub_conform` in that
  order.
