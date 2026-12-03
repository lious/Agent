# ADR 0460 — Smart silence / filler jump-cut planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 18.01

## Context

Phase 18 targets editing efficiency and delivery quality. Talking-head
and interview cuts need a deterministic planner that removes long
silences and filler while keeping a configurable breath pad, remaps
source times onto the compact timeline, and compiles an FFmpeg 7.1.5
`trim` / `atrim` / `afade` / `concat` graph that can be executed
outside the workbench. The work belongs in `packages/studio_nle_ops`
plus a local E2E script, stays Web-safe in `lib/` (no `dart:io`, no
dart2js-unsupported 64-bit integer literals), must not claim a
reserved ADR number in the originating clone, and must not wire the
default workbench (reserved for a later assembly increment).

## Decision

1. **`SilenceJumpCutConfig`** exposes three bilingual catalog presets
   via `SilenceJumpCutPreset`:

   - `podcast_tight` (播客紧凑) — −35 dBFS, min silence 200 ms,
     pre/post pad 60/80 ms, fade 16 ms
   - `youtube_talking_head` (YouTube 口播) — −38 dBFS, min silence
     400 ms, pre/post pad 100/140 ms, fade 24 ms
   - `interview_natural` (访谈自然呼吸) — −42 dBFS, min silence
     800 ms, pre/post pad 160/200 ms, fade 32 ms

   Custom parameters are range-checked. Audio fades are additionally
   capped at half the retained segment so in/out fades never cross
   the midpoint. Filler-word regions are hard-cut and are not padded
   back in. Retained slivers shorter than `minRetainedSegmentMs`
   (default 100 ms) are dropped.

2. **`SilenceJumpCutPlanner`** builds a `SilenceJumpCutPlan` from
   either a level envelope (`planFromLevelEnvelope`) or a
   pre-detected silence list (`planFromSilenceRanges`). Overlapping
   or unsorted silence ranges are merged first; breath padding may
   then merge adjacent retained segments. The plan compiles a
   deterministic `filter_complex` and `buildFfmpegArgs` argv using
   `trim` / `setpts`, `atrim` / `asetpts` / optional `afade`, and
   `concat=n=…:v=1:a=1`. The planner itself never runs FFmpeg and
   never imports `dart:io`.

3. **`JumpCutTimeMapping`** inverts source and compact-timeline
   times on retained media, snaps removed times to the neighbouring
   cut and flags them, and remaps subtitle ranges (crop, drop, or
   collapse across a cut). Configs and plans round-trip through
   lexicographic canonical JSON.

4. **`tools/local_render_ai/silence_jump_cut_e2e.sh`** (mode
   `100755`) synthesizes an 8.000 s 30 fps 320×240 `h264+aac`
   fixture, runs FFmpeg 7.1.5 `silencedetect`, compiles a
   `podcast_tight` plan in Dart, renders the compact clip, and
   checks duration, A/V sync, codecs, and leftover long silences.
   Temporary files stay under `/tmp/studio_p18_silence_jumpcut_e2e`.

   Independent E2E, observed 2026-12-03 (Asia/Shanghai): FFmpeg
   7.1.5; input `8.000000 s` `h264+aac` 30 fps; `silencedetect`
   found 4 silence ranges (`0.000–0.500 s`, `2.000–4.000 s`,
   `5.200–6.800 s`, `7.800–8.000 s`); planned output `4.119937 s`
   with 3 retained segments; measured output video `4.079960 s` /
   audio `4.120000 s` / format `4.120000 s`; A/V difference
   `0.040040 s` (≤ 0.15 s); saved `3.880000 s`; plan error
   `0.000063 s` (≤ 0.25 s); leftover silences `>= 0.8 s`: `0`.
   Script printed `E2E OK`.

## Consequences

- `packages/studio_nle_ops/lib/` stays zero `dart:io`. New
  `lib/src/silence_jump_cut/` sources contain no `0x7fff…` or
  `1 << 63` literals. The only `studio_nle_ops.dart` change is one
  appended `export 'src/silence_jump_cut/silence_jump_cut.dart';`.
  The E2E script and the package test may import `dart:io`; that
  does not ship in `lib/`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p18-silence-jumpcut` @
  `9a186c929efb58340b0c399e8feaf82f31a95f82` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_nle_ops`: 0 issues
  - `dart test packages/studio_nle_ops`: **150/150** (existing 126 +
    24 new `silence_jump_cut_test.dart` cases)
  - `bash tools/local_render_ai/silence_jump_cut_e2e.sh`: **E2E OK**
    (metrics above)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_nle_ops/lib/src/silence_jump_cut/`
  - E2E media stayed under `/tmp/`; none was left in the repo
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched. The E2E
    script mode is `100755`.
