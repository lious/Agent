# ADR 0470 — Multi-deliverable variant matrix planner

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 20.04

## Context

Phase 20 targets vocal repair, scene-cut detection, timeline health,
and multi-version delivery. A finished cut is often handed off as a
pack of aspect, language, subtitle, audio-stem, and watermark
variants, and editors need a deterministic planner that can expand
that Cartesian product, drop illegal combinations, catch filename
collisions and metadata gaps, estimate batch size and render time,
and emit a prioritized dispatch list — without encoding. The work
belongs in `packages/studio_interchange`, stays Web-safe (no
`dart:io`, no dart2js-unsupported 64-bit integer literals), must not
claim a reserved ADR number in the originating clone, and must not
wire the default workbench (reserved for a later assembly increment).

## Decision

1. **`DeliverableMatrixSpec`** describes the matrix axes — aspect
   (`16:9` / `9:16` / `1:1` / `4:5`), subtitle mode (`burned_in` /
   `soft_sidecar` / `clean_feed`), audio mix (`full_mix` /
   `me_only`), watermark (`none` / `review`), a naming template,
   and optional combination filters — and exposes three built-in
   packs via `builtInPresets` / `byId` (delivery context such as
   duration or locales can be overridden without changing
   dimensions):

   - `global_social_pack` — four social aspects (1080p 16:9,
     1080×1920 9:16, 1080 square, 1080×1350 4:5) × burned-in
     `en-US` / `zh-CN` / `ja-JP`, full mix, no watermark: 12
     MP4 variants
   - `client_review_plus_clean` — 16:9 1080p, soft `en-US` plus
     a clean feed, full mix, with filters that keep a reviewed
     watermarked cut and an unwatermarked clean master: 2 MP4
     variants
   - `broadcast_multilang_pack` — 16:9 broadcast 1080p, soft
     `en-US` / `zh-CN` / `ja-JP` plus a clean feed, full mix and
     `me_only`, dropping M&E that still carry subtitles: 5 MOV
     variants

   Custom specs reject empty axes, non-finite values, and reserved
   `none` locales on non-clean feeds. Canonical JSON folds `-0.0`
   and rejects `NaN` / `Infinity`.

2. **`DeliverableMatrixPlanner`** expands the Cartesian product,
   applies `DeliverableFilterRule`s
   (`exclude_clean_feed_with_watermark`,
   `exclude_me_only_with_subtitles`,
   `exclude_non_clean_without_watermark`), and emits a stably
   sorted `DeliverableMatrixPlan`. It flags case-insensitive
   filename collisions, illegal path characters and reserved
   device names, unverified crop safe-zone risks (for example a
   16:9 master into 9:16), burned-in caption HUD warnings on
   vertical social frames, and required-metadata gaps. Each
   variant carries a deterministic size and render-time estimate;
   queue priority ranks review watermark → clean master →
   primary-aspect languages → secondary aspects. Shuffling the
   input dimension lists never changes the plan's variants,
   issues, JSON, or Markdown.

3. **`DeliverableMatrixPlan`** (and each `DeliverableVariantItem`)
   round-trips through key-sorted canonical JSON and exports a
   byte-stable Markdown delivery table. This is a planner; it does
   not encode media or spawn FFmpeg.

## Consequences

- `packages/studio_interchange/lib/` stays zero `dart:io`. New
  `lib/src/deliverable_matrix/` sources and
  `test/deliverable_matrix_test.dart` contain no `0x7fff…` or
  `1 << 63` literals. The only `studio_interchange.dart` change is
  one appended
  `export 'src/deliverable_matrix/deliverable_matrix.dart';`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p20-deliverable-matrix` @
  `b386951943b231bede9ed4fce9c08b2ff9b56b86` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **193/193** (existing
    172 + 21 new `deliverable_matrix_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_interchange/lib/src/deliverable_matrix/`
    and `packages/studio_interchange/test/deliverable_matrix_test.dart`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
