# ADR 0447 — BrandKit profile, WCAG palette checks, and compliance auditor

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 16.04 / @字幕导出

## Context

Phase 16 needed a Web-safe document model for a brand kit: a legal
color palette with WCAG 2.1 contrast, typography size stairs and
authorized families, watermark anchor / size / opacity plus safe-area
insets, and intro / outro bumper duration rules. A deterministic
auditor must grade a usage snapshot against the profile, emit
`pass` / `warn` / `fail` findings, and attach auto-fix suggestions
without inventing artwork, fetching fonts, or writing files. The work
must not import `dart:io` into `packages/studio_document`, must not use
Dart2JS-unsafe int64-max sentinels, and must not claim a live DAM,
license server, or default-workbench chrome (reserved for Increment
16.05).

## Decision

1. **`BrandKitProfile`** is an immutable document composed of
   `BrandColorPalette`, `BrandTypographySpec`, `BrandWatermarkSpec`,
   and `BrandBumperSpec`. Schema id is `studio.brandKit.v1`. Hex
   colors are accepted as `#RRGGBB` or `#RRGGBBAA` (alpha discarded)
   and normalized to uppercase `#RRGGBB` via `normalizeBrandHex`.
   `BrandContrast` computes WCAG 2.1 relative luminance (sRGB transfer
   and Rec. 709 weights) and contrast ratio
   `(L_lighter + 0.05) / (L_darker + 0.05)`. The default body-text
   threshold is 4.5:1 (WCAG 2.1 AA). Typography requires
   `captionSizePx < subtitleSizePx < titleSizePx`. Watermark specs
   bind allowed anchors, width-fraction bounds, a maximum opacity, and
   `BrandSafeInsets` in `[0, 0.5)`. Bumper specs store min / max /
   recommended intro and outro durations plus title- and action-safe
   insets. Two built-in presets pass a self-check:
   `creator_clean_dark` (Creator Clean Dark) and
   `editorial_warm_light` (Editorial Warm Light). Invalid structure
   throws stable `BrandKitCodes` / `BrandKitException`.

2. **`BrandComplianceAuditor`** grades a `BrandUsageSnapshot` (used
   colors, fonts, contrast pairs, watermark placements, and bumper
   durations) and returns a `BrandComplianceReport`. Findings include
   palette deviation (nearest-swatch Euclidean RGB suggestion),
   insufficient contrast, unauthorized fonts, watermark overflow /
   size / opacity / unauthorized anchor, and intro / outro durations
   above max (`fail`) or below min (`warn`). Overall verdict is the
   worst finding (`pass` / `warn` / `fail`). Auto-fix payloads live
   on `BrandAutoFixSuggestion`. Profile, usage, and report documents
   have lexicographic JSON key order and a stable
   `canonicalHash` (`sha256:…`) that survives key reordering.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`. New brand-kit
  sources contain no `0x7fff…` or `1 << 63` literals. The only
  `studio_document.dart` change is one appended
  `export 'src/brand_kit/brand_kit.dart';`.
- This is a document-layer planner and auditor. It does not rasterize
  watermarks, load font files, render bumpers, or wire chrome into the
  default workbench (reserved for Increment 16.05).
- Independent verification after isolated replay of
  `/workspace/studio-p16-brand-kit` @
  `987b8200eacb2ea19d9af244e5a63ddc5002f70d` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **730/730** (existing 718 +
    12 new `brand_kit_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_document/lib/src/brand_kit/`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
