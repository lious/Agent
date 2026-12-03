# ADR 0457 — Creator publish metadata suite

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 18.04

## Context

Phase 18 targets editing efficiency and delivery quality. Creators need
a deterministic way to emit chapter timestamp blocks, validate
multi-platform titles / descriptions / tags, and produce a music
copyright attribution list that can be pasted into a description or
packed with a cut. The work belongs in `packages/studio_document`,
stays Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals), and must not claim a reserved ADR number in the originating
clone or touch the default workbench (reserved for a later assembly
increment).

## Decision

1. **`ChapterTimestampBuilder`** accepts `TimelineChapterMarker` rows
   and an optional `totalDurationMs`, and returns a
   `ChapterTimestampBuildResult`. Default rules match common YouTube
   / generic chapter practice:

   - the first chapter must start at `00:00` (`startMs == 0`)
   - at least three chapters (`publishMinChapterCount`)
   - each chapter, including the last when a total duration is
     supplied, must last at least 10 seconds
     (`publishMinChapterDurationMs`)
   - start times are strictly monotonic and non-negative
   - no chapter may start at or past the total duration
   - titles must be non-empty after trim

   The builder always emits a plain-text `chapterBlock` and a
   deterministic issue list. The whole block switches from `MM:SS` to
   `HH:MM:SS` when the total duration or any chapter start is at least
   one hour (`publishHourDurationMs`). Invalid input is reported with
   stable `PublishMetadataCodes` rather than silently rewritten.

2. **`PlatformMetadataTemplate`** exposes four built-in
   `PlatformMetadataSpec` rows: `youtube_long` (title 100,
   description 5000, tag total 500 characters), `tiktok_short` (title
   90, caption 2200, 20 topics), `instagram_reels` (caption 2200, 30
   topics), and `bilibili_video` (title 80, description 2000, 10 tags
   of 20 characters). `render` / `renderAndValidate` perform one-pass
   `{{variable}}` substitution, warn on unresolved placeholders, and
   return length / count diagnostics plus truncation or cleanup
   suggestions. Unknown platform ids are rejected with
   `PUBLISH_META_UNKNOWN_PLATFORM`.

3. **`MusicAttributionManifest`** records `MusicTrackAttribution` cues
   with license kinds `ccBy` (`CC-BY`), `royaltyFree`
   (`Royalty-Free`), and `commercialLicense` (`Commercial License`).
   Cue ranges must be valid and must not overrun the optional total
   duration. The deterministic `creditBlock` is ordered by start, end,
   title, then track id, independent of input order, and switches to
   `HH:MM:SS` at one hour. **`CreatorPublishBundle`** packages optional
   chapter and platform results with the music manifest.

   Documents use schema ids `studio.chapterTimestamps.v1`,
   `studio.platformMetadata.v1`, `studio.musicAttribution.v1`, and
   `studio.creatorPublishBundle.v1`. JSON key order is lexicographic
   and `canonicalHash` (`sha256:…`) survives key reordering.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`. New
  `lib/src/publish_metadata/` sources and
  `test/publish_metadata_test.dart` contain no `0x7fff…` or `1 << 63`
  literals. The only `studio_document.dart` change is one appended
  `export 'src/publish_metadata/publish_metadata.dart';`.
- This is a document-layer planner. It does not post to a platform,
  copy media, or wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p18-publish-meta` @
  `bce732efe660c0400edf0ba813f2cb2e76d4f496` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **776/776** (existing 750 +
    26 new `publish_metadata_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_document/lib/src/publish_metadata/` and
    `packages/studio_document/test/publish_metadata_test.dart`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
