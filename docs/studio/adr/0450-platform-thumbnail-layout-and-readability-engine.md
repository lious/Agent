# ADR 0450 — Multi-platform thumbnail layout engine and readability auditor

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 16.03 / @跨端

## Context

Phase 16 needed a Web-safe typography layout engine for overseas
platform cover / thumbnail sizes: rule-of-thirds placement of
headline, optional subtitle, and optional badge, automatic avoidance
of subject focus rectangles and platform UI chrome, honest collision
reporting, and a WCAG 2.1 contrast diagnosis with bilingual
recommendations. The work must not import `dart:io` into
`packages/studio_motion_fx`, must not use Dart2JS-unsafe int64-max
sentinels, must not rasterize or upload artwork, and must not wire
chrome into the default workbench (reserved for Increment 16.05).

## Decision

1. **`PlatformThumbnailPreset`** catalogues four built-in bilingual
   covers with safe-area insets and named exclusion zones:
   `youtube_16x9` (1280×720, YouTube 16:9 横版封面, duration badge
   in the lower-right), `shorts_tiktok_9x16` (1080×1920, Shorts /
   TikTok 9:16 竖版封面, top nav, right engagement rail, bottom
   caption / audio bar), `instagram_feed_4x5` (1080×1350, Instagram
   Feed 4:5 封面, top/bottom crop and a corner badge), and
   `x_card_16x9` (1200×675, X 卡片 16:9 封面, bottom-left
   attribution and bottom-right media badge). Unknown ids throw
   `ThumbnailComposerErrorCode.unknownPreset`.

2. **`ThumbnailLayoutEngine.compose`** is a seedless, side-effect-free
   planner. Given a `ThumbnailLayoutRequest` (preset, copy, colors,
   and one or more `ThumbnailFocalSubject` focus rects) it builds a
   fixed set of rule-of-thirds candidate slots (left / right / top /
   bottom thirds), scores them by obstacle overlap, rule-of-thirds
   affinity, and a fixed tie-break, and places headline / subtitle /
   badge inside the safe area while preferring to avoid subjects and
   exclusion zones. `ThumbnailCompositionPlan` records pixel and
   normalized boxes (`ThumbnailPixelRect` / `ThumbnailNormRect`) plus
   a `ThumbnailCollisionReport` that honestly flags `subject`,
   `exclusion_zone`, and `element_overlap` collisions — it never
   invents a zero-collision result when boxes still overlap.

3. **`ThumbnailReadabilityReport.evaluate`** computes WCAG 2.1
   contrast from sRGB relative luminance (black/white is 21:1) and
   grades `aaa` (≥7:1), `aaNormal` (≥4.5:1), `aaLarge` (≥3:1), or
   `fail`. When contrast is below AA normal it recommends a
   high-contrast stroke (2 px, or 4 px on `fail`) and an opaque
   backdrop plate. Diagnoses are bilingual (`diagnosis` /
   `diagnosisZh`). Plan, preset, and report documents have
   lexicographic JSON key order and a byte-identical
   `toCanonicalJson` round-trip.

## Consequences

- `packages/studio_motion_fx/lib/` stays zero `dart:io`. New
  thumbnail sources contain no `0x7fff…` or `1 << 63` literals. The
  only `studio_motion_fx.dart` change is one appended
  `export 'src/thumbnail/thumbnail.dart';`.
- This is a layout planner and auditor. It does not rasterize a
  cover, detect faces, call a platform API, or wire chrome into the
  default workbench (reserved for Increment 16.05).
- Independent verification after isolated replay of
  `/workspace/studio-p16-thumbnail-composer` @
  `427b2f71178c2e45d8b1a4a59beefb4a045832b0` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **182/182** (existing 167 +
    15 new `thumbnail_composer_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_motion_fx/lib/src/thumbnail/`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
