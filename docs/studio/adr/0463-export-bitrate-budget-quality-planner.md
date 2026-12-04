# ADR 0463 — Export bitrate budget and quality tradeoff planner

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 19.04

## Context

Phase 19 targets multicam alignment, highlight editing, and delivery
budgets. Creators need a deterministic planner that can take a cut's
duration, source resolution and frame rate, a scene-complexity class,
and a platform or file-size cap, then recommend a codec, bitrate,
optional resolution / frame-rate step-down, a 0–100 quality score,
and a 2-pass suggestion — without actually encoding. The work belongs
in `packages/studio_interchange`, stays Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals), must not claim a
reserved ADR number in the originating clone, and must not wire the
default workbench (reserved for a later assembly increment).

## Decision

1. **`ExportBudgetPreset`** exposes five built-in delivery caps via
   `byId` / `builtInPresets`:

   - `discord_25mb` — 25 MB, 1080p60 H.264 in MP4 (also H.265 / AV1)
   - `email_50mb` — 50 MB, 1080p30 H.264 in MP4 (also H.265 / AV1)
   - `tiktok_vertical_1080p` — 287 MB, 1080×1920 60 fps H.264 or
     H.265 in MP4
   - `youtube_4k_hdr` — 2048 MB planning budget, 3840×2160 60 fps,
     default H.265 (also H.264 / AV1)
   - `archive_master_prores` — ProRes 422 mezzanine in MOV, 4K60,
     65536 MB planning ceiling

   Each preset records a container, default and compatible codecs,
   audio bitrate floors, a minimum acceptable bits-per-pixel, and
   resolution / frame-rate caps. Custom presets reject inverted or
   non-finite values. Canonical JSON folds `-0.0` and round-trips
   with lexicographic keys.

2. **`ExportBudgetPlanner`** consumes an `ExportBudgetRequest`
   (duration in seconds or milliseconds, source width / height /
   fps, and a scene class: `static_talking_head`, `standard_vlog`,
   or `high_motion_gaming`). For one codec, `plan` allocates video
   bitrate after audio and muxing overhead, then steps down the
   resolution ladder (`2160`…`360`, even, aspect-preserving) and
   may drop frame rate (not below 30 fps until further downscale is
   required) so the effective BPP stays acceptable. Tight budgets
   recommend 2-pass encoding; generous YouTube 4K HDR plans can
   sit at a saturation bitrate without 2-pass. H.265 and AV1 are
   modelled as 1.45× and 1.75× more bit-efficient than H.264.
   Impossible budgets emit warnings and never go negative.
   `compare` ranks every candidate codec and returns a recommended
   plan plus a reason.

3. **`ExportQualityComparisonReport`** (and each `ExportBudgetPlan`)
   carries a deterministic 0–100 quality score and a VMAF *proxy*
   interval (a model estimate, not a measured VMAF run). Reports
   export key-sorted canonical JSON and a byte-stable `toMarkdown()`
   comparison table. This is a planner; it does not encode media or
   spawn FFmpeg.

## Consequences

- `packages/studio_interchange/lib/` stays zero `dart:io`. New
  `lib/src/export_budget/` sources and
  `test/export_budget_test.dart` contain no `0x7fff…` or `1 << 63`
  literals. The only `studio_interchange.dart` change is one
  appended `export 'src/export_budget/export_budget.dart';`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p19-export-budget` @
  `7af8acd325ba5cc86ba9887a37e1d871cf972796` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_interchange`: 0 issues
  - `dart test packages/studio_interchange`: **172/172** (existing
    157 + 15 new `export_budget_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_interchange/lib/src/export_budget/` and
    `packages/studio_interchange/test/export_budget_test.dart`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
