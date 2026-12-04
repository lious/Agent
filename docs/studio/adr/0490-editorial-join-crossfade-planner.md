# ADR 0490 — Editorial join crossfade planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 24.04

## Context

Phase 24 is an editorial-polish and legal-delivery suite: dialogue-
driven J/L-cut handles, an editorial transition pack, broadcast-
legal range limiting, and short audio crossfades at edit joins.
Editors need a Web-safe planner that, given already-aligned cut
points or two PCM windows plus a fade duration and curve, emits a
deterministic FFmpeg 7.1.5 join graph that softens hard-cut clicks
without inventing room tone, overlapping into negative durations,
or replacing 22.01 room-tone heal, ducking, dialogue cleanup,
loudness conform, or dub/VO timing conform. The work belongs in
`packages/studio_audio_dsp/lib/src/edit_join_smooth/`.
`room_tone/`, `ducking/`, `dialogue_cleanup/`, `loudness_conform/`,
`dub_conform/`, `silence_detect.dart`, and `stems/` were left
untouched. Because dest already exported `room_tone` and
`dub_conform` from Phase 22–23, isolated replay kept those
exports in dest order and only appended
`export 'src/edit_join_smooth/edit_join_smooth.dart';`. The
increment must stay Web-safe (no `dart:io`, no dart2js-unsupported
64-bit integer literals; sample caps use `(1 << 53) - 1`), must
not claim a reserved ADR number in the originating clone, and
must not wire the default workbench (reserved for 24.05).

## Decision

1. **`EditJoinSmoothPreset` / `EditJoinSmoothPresetId`** catalogue
   four presets. Fade curves map `linear` → FFmpeg `tri` and
   `equal_power` → `hsin`. Chosen distinguishable defaults:

   - `jump_cut_soft` — 10 ms, equal-power (`hsin`), 5 ms
     duration tolerance
   - `interview_gap` — 30 ms, equal-power (`hsin`), 8 ms
     tolerance
   - `music_edit` — 60 ms, equal-power (`hsin`), 10 ms
     tolerance
   - `hard_cut_report` — 0 ms, no fade (the unused curve is
     stored as linear / `tri`); concat only. If a seam peak was
     already provided it is reported; the planner does not open
     media or invent peaks.

2. **`EditJoinSmoothPlanner`** accepts `EditJoinSmoothInput.twoWindows`
   or `EditJoinSmoothInput.fromCutPoints` and compiles an
   `EditJoinSmoothPlan` with per-join `EditJoinSmoothJoinPlan`s,
   an `EditJoinSmoothFilterSpec`, and warnings. Default smooth
   graphs use two-input FFmpeg 7.1.5 `acrossfade` (no `n` /
   `inputs` option on this binary): `d` is seconds, `o=1`
   overlaps (`len0+len1-d`), and `c1`/`c2` are `hsin` or `tri`.
   The default graph does not emit `afade`. Hard cuts use
   `concat=n=…:v=0:a=1`. A requested fade that would exceed an
   available handle is shortened (never negative) and warned as
   `crossfade_shortened_for_media_edge`; a non-zero fade asked of
   `hard_cut_report` is ignored as `requested_crossfade_ignored`;
   a 0 ms hard join also records `hard_cut_no_fade`; missing
   supplied peaks record `seam_peak_unmeasured`.
   `inspectEditJoinSmoothSeam` reports an already-measured seam
   and does not fill silence with room tone. Plans round-trip
   through key-sorted canonical JSON. The planner does not spawn
   FFmpeg and does not import `dart:io`.

3. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only
   `export 'src/edit_join_smooth/edit_join_smooth.dart';`
   after `room_tone` and `dub_conform`. This module only **plans
   editorial join smoothing**; it does not replace 22.01
   room-tone heal or other DSP paths.

4. **`tools/local_render_ai/edit_join_smooth_e2e.sh`** (mode
   `100755`) synthesizes two 1.000 s / 48 kHz / 48000-sample
   mono beds (1000 Hz ending at +1, 400 Hz starting at −1, so
   the unsmoothed join is a −2.0 polarity click), plans
   `jump_cut_soft` and `hard_cut_report`, composites both graphs
   with real FFmpeg 7.1.5, and checks duration, sample count,
   and seam click. Temporary media lives under
   `/tmp/studio_p24_edit_join_smooth_e2e` (or
   `STUDIO_P24_EDIT_JOIN_SMOOTH_E2E_DIR`) and is removed on exit.

## Consequences

- New `lib/src/edit_join_smooth/` sources and
  `test/edit_join_smooth_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (sample caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p24-edit-join-smooth` @
  `1a47c536ad22c6c5c3f21d81cfb09b586234e313` onto dest HEAD
  `3ef74b3180d0f518d021a356c4ad52c76c7c778b` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **334/334**
    (post-23.01 baseline 318 + **16/16** in
    `edit_join_smooth_test.dart`)
  - `bash tools/local_render_ai/edit_join_smooth_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5. Two 1.000 s / 48000-sample
    mono fixtures, unsmoothed jump −2.0:
    - `jump_cut_soft`: filter
      `[0:a][1:a]acrossfade=d=0.01:o=1:c1=hsin:c2=hsin[ejs_out]`,
      measured 1.990000 s / 95520 samples (expected 1.990,
      tolerance 5 ms), seam peak 1.000000, seam click 0.130528
    - `hard_cut_report`: filter
      `[0:a][1:a]concat=n=2:v=0:a=1[ejs_out]` (no
      `acrossfade` / `afade`), warning `hard_cut_no_fade`,
      measured 2.000000 s / 96000 samples, seam peak
      1.000000, seam click 2.000000, exact delta −2.000000
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media. (An earlier run against the script's
    default shared workdir observed a truncated 0.928667 s
    jump render, consistent with a colliding `/tmp` path;
    two subsequent official-script reruns, including one on
    a unique `STUDIO_P24_EDIT_JOIN_SMOOTH_E2E_DIR`, both
    printed **E2E OK** with the numbers above. The script
    was not modified.)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `room_tone`,
  `dub_conform`, and `edit_join_smooth` in that order.
