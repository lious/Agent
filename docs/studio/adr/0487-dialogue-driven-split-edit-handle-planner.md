# ADR 0487 — Dialogue-driven J/L-cut handle planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 24.01

## Context

Phase 24 is an editorial-polish and legal-delivery suite:
dialogue-driven J/L-cut handles, an editorial transition pack,
broadcast-legal range limiting, and short audio crossfades at
edit joins. Editors need a Web-safe planner that, given already-
aligned picture cuts plus optional word-level timestamps, emits
deterministic J-cut / L-cut / overlap / straight handles and an
FFmpeg 7.1.5 compose graph (`trim` / `atrim` / `concat` /
`acrossfade`) without inventing ASR, producing negative
durations, or replacing the existing `SplitEditJLCutOp` / manual
apply path. The work belongs in
`packages/studio_nle_ops/lib/src/split_edit_handles/`.
`ops.dart`, `editorial_apply.dart`, `silence_jump_cut/`,
`filler_cut/`, `broll_insert/`, and `multicam_auto_switch/` were
left untouched. Isolated replay kept dest barrel order (ending
in `filler_cut` then `multicam_auto_switch` after Phase 23.02)
and only appended
`export 'src/split_edit_handles/split_edit_handles.dart';`. The
increment must stay Web-safe (no `dart:io`, no dart2js-
unsupported 64-bit integer literals; caps use `(1 << 53) - 1`),
must not claim a reserved ADR number in the originating clone,
and must not wire the default workbench (reserved for 24.05).

## Decision

1. **`SplitEditHandlePreset` / `SplitEditHandleConfig`** catalogue
   four presets at 30 fps with distinguishable, interview-scale
   defaults (about 8–12 frames of lead on the interview grade):

   | Preset | J lead | L lag | Max lead / lag | Min picture handle |
   | --- | --- | --- | --- | --- |
   | `interview_natural` | 10 frames / 333 ms | 0 | 16 / 16 frames | 12 frames |
   | `documentary_overlap` | 16 frames / 533 ms | 16 frames / 533 ms | 24 / 24 frames | 16 frames |
   | `podcast_tight_handles` | 4 frames / 133 ms | 4 frames / 133 ms | 8 / 8 frames | 8 frames |
   | `trailer_punch` | 6 frames / 200 ms | 2 frames / 67 ms (asymmetric, short) | 10 / 8 frames | 6 frames |

2. **`SplitEditHandlePlanner`** accepts already-aligned
   `SplitEditShotSpan`s and optional
   `SplitEditHandleWordTimestamp`s, and compiles a
   `SplitEditHandlePlan` / `SplitEditHandleOutcome` of
   `PlannedSplitEditHandle`s (`SplitEditHandleKind`: `j_cut` /
   `l_cut` / `overlap` / `straight`) or
   `SuppressedSplitEditHandle`s. With no word-level timestamps
   the planner uses the picture cut plus the preset; it does not
   invent ASR. `interview_natural` is a classic J-cut (audio
   hard-cuts at T−lead, no overlap). The other three presets
   overlap across the cut and use `acrossfade`. With word-level
   timestamps, handles are derived only from nearby dialogue
   (word start before the cut → J; a word that crosses the cut
   and ends after it → L). Missing nearby words yield a
   straight cut for that point; the planner does not fall back
   to the preset or invent words. `requireWordTimestamps: true`
   with a null or empty word list fails as
   `SPLIT_EDIT_HANDLES_MISSING_WORD_TIMESTAMPS`. Other error
   codes: `SPLIT_EDIT_HANDLES_INVALID_WORD_TIMESTAMPS`,
   `SPLIT_EDIT_HANDLES_INVALID_WORD_INDEX`,
   `SPLIT_EDIT_HANDLES_INVALID_SOURCE_DURATION`,
   `SPLIT_EDIT_HANDLES_INVALID_SHOTS`,
   `SPLIT_EDIT_HANDLES_DUPLICATE_SHOT_ID`. Suppressions /
   warnings that never produce a negative duration:
   `locked`, `cuts_too_close`, `min_picture_handle`,
   `insufficient_duration`, `handle_exceeds_max_lead`,
   `handle_exceeds_max_lag`, `handle_clamped`.
   `SplitEditJlCutOpPayload.delta` is the already-reduced
   `Q.toJson()` shape and can be passed to the existing
   `SplitEditJLCutOp`; this module does not re-declare that op
   or subclass `NleOp`. `compileSplitEditHandleFfmpegCompose`
   emits the compose graph. The planner does not spawn FFmpeg
   and does not import `dart:io`.

3. **`studio_nle_ops.dart`** on dest keeps the existing order
   and appends only
   `export 'src/split_edit_handles/split_edit_handles.dart';`
   after `filler_cut` and `multicam_auto_switch`. This module
   only **plans J/L-cut handles**; it does not replace the
   manual apply path in `editorial_apply.dart`.

4. **`tools/local_render_ai/split_edit_handles_e2e.sh`** (mode
   `100755`) synthesizes an 8.000 s / 30 fps / 320×240
   red/blue/green three-shot fixture (picture cuts at 3000 ms
   and 6000 ms; 440 / 880 / 1320 Hz tones), plans the four
   presets plus a scripted (not ASR) dialogue J-then-L case and
   suppression cases, composites interview / dialogue / overlap
   graphs with real FFmpeg 7.1.5, and checks picture-cut
   timing, audio-switch offsets, duration, and A/V delta.
   Temporary media lives under a unique
   `/tmp/studio_split_edit_handles_e2e.XXXXXX` workdir and is
   removed on exit.

## Consequences

- New `lib/src/split_edit_handles/` sources and
  `test/split_edit_handles_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p24-split-edit-handles` @
  `c9c3d4ae27742d82b4bcb0021c44ba266229631b` onto dest HEAD
  `0f53818766286dcc01f0aad195740b5a43c6c138` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_nle_ops`: 0 issues
  - `dart test packages/studio_nle_ops`: **255/255**
    (post-23.02 baseline 229 + **26/26** in
    `split_edit_handles_test.dart`)
  - `bash tools/local_render_ai/split_edit_handles_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5. Picture cuts stay at 3000 ms /
    6000 ms (2.900 s still red/blue, 3.100 s / 6.100 s already
    blue/green):
    - `interview_natural` classic J-cuts: audio switches at
      2.662 s / 5.662 s (planned 2.667 / 5.667, error 5.0 ms)
    - `dialogue_jl` (scripted word-level timestamps, not ASR):
      J then L at 2.662 s and 6.328 s (planned 2.667 / 6.333,
      error 5.0 ms); at 6.15 s picture is already green while
      audio is still 880 Hz
    - Preset lead/lag: interview 333/0, documentary 533/533
      (overlap window at 2.90 s holds both 440 Hz and 880 Hz),
      podcast 133/133, trailer 200/67
    - Suppressions: locked cuts stay straight; too-close cuts
      `min_picture_handle`; short preroll lead clamped to
      100 ms (`insufficient_duration`, `handle_clamped`);
      missing words return
      `SPLIT_EDIT_HANDLES_MISSING_WORD_TIMESTAMPS`
    - Finished piece: planned 8.000 s, measured 7.966667 s
      (error 0.033333 s, ≤ 0.15 s slop), 240 frames, A/V
      delta 0.009667 s
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `filler_cut`,
  `multicam_auto_switch`, and `split_edit_handles` in that
  order.
