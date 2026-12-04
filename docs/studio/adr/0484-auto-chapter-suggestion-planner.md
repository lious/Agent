# ADR 0484 — Auto chapter suggestion planner and ffmetadata E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 23.03

## Context

Phase 23 is a delivery and live-cut suite: VO/narration timing
alignment, speaker-energy multicam auto-switch, auto chapter
suggestions, and slate / lower-third / end-card packaging. Editors
need a Web-safe planner that, given optional word/sentence captions,
long pauses, highlight/hook segments, a programme duration, and a
preset, emits chapter markers compatible with the existing
Increment 18.04 `ChapterTimestampBuilder` path (`startMs == 0` on
the first chapter, at least `publishMinChapterCount`, each at least
`publishMinChapterDurationMs`) plus a deterministic ffmetadata
document that real FFmpeg can mux and FFprobe can read back. The
work belongs in `packages/studio_document/lib/src/chapter_suggest/`.
This increment only **suggests** markers for that existing publish-
metadata path; it does **not** replace 18.04 publish-metadata
export and does not modify `publish_metadata/` sources. It must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals), must not claim a reserved ADR number in the originating
clone, and must not wire the default workbench (reserved for a
later assembly increment).

## Decision

1. **`ChapterSuggestPlanner.plan`** takes a `ChapterSuggestRequest`
   (optional cues, pauses, highlights, `programDurationMs`, and a
   preset id) and returns a `ChapterSuggestPlan`: a list of
   `TimelineChapterMarker` values, diagnostics, and a
   `canonicalHash`. Successful plans are valid for
   `ChapterTimestampBuilder` (`isValid == true`) without changing
   that builder or the `publishMinChapterCount` (3) /
   `publishMinChapterDurationMs` (10000) constants. Missing
   structure cues return `insufficientStructureCues`; too few
   surviving chapters return `tooFewChapters`. The planner never
   invents ASR. Titles come only from provided cues or a neutral
   `Chapter N` placeholder.

2. **Four presets** are catalogued via `ChapterSuggestPresetIds`:

   - `youtube_generic`
   - `podcast_episode`
   - `tutorial_sections`
   - `highlight_derived`

3. **`ChapterSuggestPlan.toFfmetadata()`** writes a deterministic
   ffmetadata document with `TIMEBASE=1/1000`. Canonical JSON uses
   a fixed key order; the hash is stable across a round trip.

4. **`studio_document.dart`** appends only
   `export 'src/chapter_suggest/chapter_suggest.dart';`.
   `publish_metadata/` is not imported for mutation, re-exported
   beyond the existing barrel line, or modified.

5. **`tools/local_render_ai/chapter_suggest_e2e.sh`** (mode
   `100755`) plans a 60.000 s `youtube_generic` fixture, muxes the
   compiled ffmetadata into a 320×180 color-bar + silence plate
   with real FFmpeg 7.1.5, and compares FFprobe / ffmetadata
   readback to the planned markers. Temporary media lives only
   under `/tmp/studio_chapter_suggest_e2e.*` and is removed on
   exit.

## Consequences

- New `lib/src/chapter_suggest/` sources and
  `test/chapter_suggest_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p23-chapter-suggest` @
  `f3cbf7b06cf13725c2c91816764eaf807b9c2352` onto dest HEAD
  `0b60ea0a36163c25f0f2df193e339c0430da10d3` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **863/863**
    (baseline after 21.03 was 839 + **24/24** in
    `chapter_suggest_test.dart`)
  - `bash tools/local_render_ai/chapter_suggest_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 / FFprobe, 60.000 s color bars
    + silence, preset `youtube_generic`. Planned and FFprobe
    chapter counts are both 3, `chapters_all_match=true`,
    `first_chapter_start_is_zero=true`. Readback:
    chapter[0] `start_time=0.000000` / `startMs=0` /
    title=`Cold Open`;
    chapter[1] `start_time=20.000000` / `startMs=20000` /
    title=`Studio Interview`;
    chapter[2] `start_time=40.000000` / `startMs=40000` /
    title=`Q&A Highlights`.
    Planner hash
    `sha256:9fbe780940139cd7a4a8fba39822b4e1589fd10bc37aecf3d5e5e3104404ccba`.
    Workdir `/tmp/studio_chapter_suggest_e2e.*` was removed;
    the repo had no leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. The source clone was left unmodified.
