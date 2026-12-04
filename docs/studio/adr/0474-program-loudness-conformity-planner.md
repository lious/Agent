# ADR 0474 — Program loudness conformity planner and FFmpeg loudnorm E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 21.01

## Context

Phase 21 covers program loudness compliance, dialogue-driven B-roll
placement, client review notes, and shot-level grade transfer.
Existing `lib/src/loudness/` and `platform_loudness` contracts already
measure or describe loudness; delivery still needs a Web-safe planner
that can take already-measured integrated / short-term / LRA / true-
peak figures, select a catalogued delivery target, compile a
deterministic two-pass FFmpeg 7.1.5 `loudnorm` graph, and prove that
graph on a real encode — without modifying the older loudness
modules or claiming that a platform or broadcast authority has
reviewed the programme. The work belongs in
`packages/studio_audio_dsp/lib/src/loudness_conform/`, must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals), must not claim a reserved ADR number in the originating
clone, and must not wire the default workbench (reserved for a later
assembly increment).

## Decision

1. **`LoudnessConformPreset`** catalogues four delivery targets, all
   with a `loudnorm` LRA target of 11 LU and a true-peak overshoot
   tolerance of 0.1 dB:

   - `ebu_r128_broadcast` — −23.0 LUFS / −1.0 dBTP, LRA cap 18 LU,
     integrated tolerance ±1.0 LU
   - `youtube_streaming` — −14.0 LUFS / −1.0 dBTP, LRA cap 20 LU,
     ±1.0 LU
   - `podcast_spotify` — −16.0 LUFS / −1.0 dBTP, LRA cap 16 LU,
     ±1.0 LU
   - `netflix_delivery` — −27.0 LUFS / −2.0 dBTP, LRA cap 20 LU,
     ±2.0 LU

2. **`LoudnessConformPlanner`** computes required gain as
   target integrated minus measured integrated. If the predicted
   true peak would exceed the ceiling, a limiter threshold is set
   to the true-peak cap. Because the input already carries measured
   I / LRA / TP, the planner always recommends two-pass `loudnorm`.
   A missing `measured_thresh` defaults to integrated minus 10 LU.
   The compiled graph follows the FFmpeg 7.1.5 `loudnorm` help
   string:
   `-af loudnorm=I=...:TP=...:LRA=...:measured_I=...:measured_LRA=...:measured_TP=...:measured_thresh=...:offset=...:linear=true`.
   The second-pass key order reuses the existing
   `LoudnormParameters.keyOrder`. Plans round-trip through
   key-sorted canonical JSON. Existing `loudness/` and
   `platform_loudness` sources are not modified.

3. **`tools/local_render_ai/loudness_conform_e2e.sh`** (mode
   `100755`) synthesizes a 20 s 48 kHz stereo fixture, compiles
   EBU and YouTube plans, runs a real two-pass `loudnorm`, and
   checks integrated loudness and true peak against the preset
   windows. Temporary media lives only under `/tmp/` and is
   removed on exit. The planner itself does not spawn FFmpeg.

## Consequences

- New `lib/src/loudness_conform/` sources contain no `dart:io`
  imports and no JS-unsafe int64-max literals. The only
  `studio_audio_dsp.dart` change is one appended
  `export 'src/loudness_conform/loudness_conform.dart';`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p21-loudness-conform` @
  `f42c2906aa1c0bb5f489366a9a9714a52d251d9a` into
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **289/289**
    (baseline 269 + **20/20** in `loudness_conform_test.dart`)
  - `bash tools/local_render_ai/loudness_conform_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5. Source
    I=−9.500 LUFS, S=−9.400 LUFS, LRA=0.000 LU, TP=−0.200 dBTP.
    EBU R128 broadcast I=−23.000 LUFS (target −23.0 ±1.0,
    delta +0.000 LU), TP=−13.600 dBTP. YouTube streaming
    I=−14.000 LUFS (target −14.0 ±1.0, delta +0.000 LU),
    TP=−4.600 dBTP. Applied EBU filter:
    `loudnorm=I=-23.0:TP=-1.0:LRA=11.0:measured_I=-9.56:measured_LRA=0.00:measured_TP=-0.18:measured_thresh=-19.56:offset=0.00:linear=true:print_format=json`.
    Workdir `/tmp/studio_p21_loudness_conform_e2e` was removed;
    the repo had no leftover media.

  The source clone was not modified (HEAD remained
  `f42c2906aa1c0bb5f489366a9a9714a52d251d9a`, working tree clean).
