# ADR 0478 — Filler-word / disfluency cut planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 22.02

## Context

Phase 22 is a creator finishing suite: room-tone fill, filler-word
cut, social-caption burn-in, and chroma-key / despill. Editors need
a Web-safe planner that, given already-aligned word timestamps,
emits ripple-cut intervals for filled pauses and disfluencies
(`um` / `uh` / `you know` / `嗯`, plus a conservative English
`like` disambiguation) and compiles a deterministic FFmpeg
`trim` / `concat` command, then proves it on a real coloured
fixture. The work belongs in
`packages/studio_nle_ops/lib/src/filler_cut/`. Public types use the
`FillerCut*` / `FillerRippleCutInterval` / `FillerKeptSegment`
names so they do not collide with `studio_document`'s
`RippleDeleteInterval` / `TextBasedEditEngine` /
`WordLevelCaptionBinding` or with `silence_jump_cut`'s
`FillerWordRegion`. This increment only emits cut intervals; it
does **not** invent ASR (missing or empty word timestamps raise
`FILLER_CUT_MISSING_WORD_TIMESTAMPS`), does **not** fill room
tone (that is Increment 22.01 / ADR 0477), and does **not**
replace `text_based_edit` or `silence_jump_cut`. Those sources
were left untouched. The increment must stay Web-safe (no
`dart:io`, no dart2js-unsupported 64-bit integer literals), must
not claim a reserved ADR number in the originating clone, and must
not wire the default workbench (reserved for a later assembly
increment).

## Decision

1. **`FillerCutPreset` / `FillerCutConfig`** catalogue three
   presets via `builtInPresets` / `byId`. The Phase 22 plan did
   not specify numeric pad / min-keep values; the following
   distinguishable defaults are used, all at 30 fps:

   - `podcast_tight` — pad 40/40 ms, minKeep 80 ms, sentence-start
     protect off, minFiller 0 ms
   - `interview_safe` — pad 80/100 ms, minKeep 200 ms,
     sentence-start protect on, minFiller 80 ms
   - `presentation_clear` — pad 50/60 ms, minKeep 120 ms,
     sentence-start protect on, minFiller 40 ms

   The sentence-start gap constant is `sentenceGapMs = 700`.
   English `like` is kept as `lexical_like` when followed by an
   article / `to` or a content phrase, cut when isolated, after a
   long pause, or adjacent to other fillers, and kept by default
   when the reading is ambiguous.

2. **`FillerCutPlanner`** takes a validated config plus
   `FillerCutWordTimestamp` tokens and emits a deterministic
   `FillerCutPlan`: `FillerRippleCutInterval` windows,
   `FillerCutSuppressedHit` reasons (including
   `sentence_start_protect`, `lexical_like`, and `locked`),
   `FillerKeptSegment` remnants, a `FillerCutOutcome` summary, and
   compiled `FillerCutFfmpegCommand` trim/concat graphs. Plans
   round-trip through key-sorted canonical JSON. The planner does
   not spawn FFmpeg and does not invent word timings.

3. **`studio_nle_ops.dart`** appends only
   `export 'src/filler_cut/filler_cut.dart';`.
   `packages/studio_document/lib/text_based_edit.dart` and
   `lib/src/silence_jump_cut/` are not imported, re-exported, or
   modified.

4. **`tools/local_render_ai/filler_cut_e2e.sh`** (mode `100755`)
   synthesizes an 8.000 s / 320×240 / 30 fps colour-and-tone
   fixture, first asserts that a missing-timestamp request raises
   `FILLER_CUT_MISSING_WORD_TIMESTAMPS`, then runs the planner on
   known word timings (no ASR), applies the compiled FFmpeg cut
   command with real FFmpeg 7.1.5, and checks planned vs measured
   duration, A/V delta, removed filler windows, and kept markers.
   Temporary media lives only under `/tmp/studio_filler_cut_e2e.*`
   and is removed on exit.

## Consequences

- New `lib/src/filler_cut/` sources and
  `test/filler_cut_planner_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p22-filler-cut` @
  `b7a061b9ede28dfa696cea67f556e5bbf4af284f` onto dest HEAD
  `5674cd8cf14490027f71031318eb9413a4d79963` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_nle_ops`: 0 issues
  - `dart test packages/studio_nle_ops`: **217/217**
    (baseline 203 + **14/14** in `filler_cut_planner_test.dart`)
  - `bash tools/local_render_ai/filler_cut_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5. Missing timestamps:
    `FILLER_CUT_MISSING_WORD_TIMESTAMPS`. Cuts:
    `2000-2400 um`, `3200-3800 you know`, `5200-5600 嗯`.
    Suppressed: sentence-start `Um`
    (`sentence_start_protect`), locked `uh`, lexical `like`
    (`lexical_like`). Planned remaining 6.600 s, measured
    6.600000 s, error 0.000000 s, 198 frames. Video 6.566667 s,
    audio 6.600 s, A/V delta 0.033333 s (≤ 0.15 s). Opening
    grey speech and the remapped magenta locked `uh` (5.200 s)
    remain; red / blue / yellow cut windows are gone. Workdir
    `/tmp/studio_filler_cut_e2e.*` was removed; the repo had
    no leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. The source clone was left unmodified.
