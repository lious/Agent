# ADR 0467 — Timeline health analyzer and lossless auto-fix planner

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 20.03

## Context

Phase 20 targets vocal repair, scene-cut detection, timeline health,
and multi-version delivery. Before a sequence is rendered or handed
off, editors need a deterministic, Web-safe diagnostic that can
surface structural defects in a timeline snapshot — micro-gaps,
illegal overlaps, missing or out-of-range media, caption problems,
orphan keyframes, and empty or unused tracks and assets — and then
propose lossless, previewable, reversible repairs without mutating
the document until the operator applies them.

The work belongs in `packages/studio_document`, must not import
`dart:io` or use dart2js-unsupported 64-bit integer literals, must
not claim a reserved ADR number in the originating clone, and must
not wire the default workbench (reserved for a later assembly
increment).

## Decision

1. **`TimelineHealthAnalyzer`** performs a deterministic full-pass
   inspection of a `TimelineHealthSnapshot` (tracks, clips, captions,
   keyframes, and assets). It reports six issue categories with
   stable ids, descriptions, and a fixed sort (severity, then start
   time, category, code, and `issueId`):

   - **micro-gaps** — `0 < gapMs < 100` (configurable) on video or
     audio tracks, severity `warning`; subtitle tracks are ignored
   - **clip conflicts** — same-track overlaps and zero, negative, or
     negative-start durations, severity `error`
   - **media references** — offline or missing assets and
     `sourceOutMs` past the source duration
   - **captions** — overlaps, blank text, and cues that exceed the
     resolved program end (derived from the maximum video/audio
     `endMs` when not supplied)
   - **orphan keyframes** — missing parent clip or time outside the
     clip range
   - **tracks and assets** — empty tracks, muted tracks, and orphan
     (unreferenced) assets

2. **`TimelineAutoFixPlanner`** consumes the analyzer output and
   emits a `TimelineHealthReport` with a clamped 0–100 health score
   (default penalties: error 25, warning 8, info 2), a grade of
   `healthy` / `needsAttention` / `critical` (`critical` when any
   error is present or the score is below 60), and a list of
   lossless `TimelineFixAction`s:

   - snap-close micro-gaps by extending the previous clip when its
     source can cover the gap, otherwise shifting the next clip
     (`extendPrevious` / `shiftNext`)
   - prune orphan keyframes or clamp their time into the parent clip
   - trim captions that overrun the program end, and remove blank
     captions
   - remove empty tracks

   Locked tracks (unless `autoFixLockedTracks` is enabled) and
   `userEdited` captions (when `protectUserEditedCaptions` is
   true, the default) are never auto-fixed. Overlaps, offline or
   missing media, muted tracks, and orphan assets stay on
   `manualReviewIssueIds`. `applySafeFixes` returns a
   `TimelineFixPreview` that never mutates the input snapshot and
   can be undone with `revert()`.

3. All models, configs, reports, and previews support key-sorted
   canonical JSON round-trips and a stable `canonicalHash`
   (`sha256:…`). Integer arithmetic saturates at the JS-safe maximum
   `(1 << 53) - 1`. This is a planner; it does not write the project
   document or spawn FFmpeg.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`. New
  `lib/src/timeline_health/` sources and
  `test/timeline_health_test.dart` contain no `0x7fff…` or
  `1 << 63` literals (the latter appears only in a comment that
  forbids it). The only `studio_document.dart` change is one
  appended `export 'src/timeline_health/timeline_health.dart';`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p20-timeline-health` @
  `2c82a25c30b41c8d118185ae70026dc352fdabf2` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **820/820** (existing
    803 + 17 new `timeline_health_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_document/lib/src/timeline_health/` and
    `packages/studio_document/test/timeline_health_test.dart`
  - `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
