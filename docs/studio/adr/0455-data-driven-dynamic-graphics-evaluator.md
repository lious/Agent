# ADR 0455 — Data-driven dynamic graphics specs and frame evaluator

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 17.03

## Context

Phase 17 targets batch production. Creators need deterministic,
data-driven motion-graphics widgets (chapter bars, countdowns, lower-
third stat cards, and rolling metric counters) that evaluate to a
layout and formatted string at any `timeMs` and canvas aspect, without
rasterizing in the workbench. The work belongs in
`packages/studio_motion_fx`, stays Web-safe (no `dart:io`, no dart2js-
unsupported 64-bit integer literals), and must not claim a reserved
ADR number in the originating clone or touch the default workbench
(reserved for Increment 17.05).

## Decision

1. **`DataGraphicWidgetSpec`** catalogues four bilingual built-in
   widgets with stable wire ids:

   - `chapter_progress_bar` — chapter progress bar / 章节进度条
   - `countdown_timer` — countdown timer / 倒计时器
   - `lower_third_stat_card` — lower-third stat card / 底部数据卡片
   - `live_metric_counter` — live metric counter / 滚动数字指标

   Each spec carries a nine-point safe-area `DataGraphicAnchor`, start
   and end times with fade-in / fade-out validation, a
   `DataGraphicEasing` curve (`linear` / `easeIn` / `easeOut` /
   `easeInOut` / `smoothstep`), and a typed payload plus format rule
   (`DataGraphicCountdownFormat`, `DataGraphicFormatRule`).

2. **`DataGraphicEvaluator.evaluate`** takes a spec, `timeMs`, and a
   `DataGraphicAspectRatio` (`16:9` / `9:16` / `1:1`) and returns a
   `DataGraphicFrameState`: normalized and eased progress in `[0, 1]`,
   the active chapter title and intra-chapter progress, a formatted
   countdown (for example `00:15` → `00:00`), an eased rolling-number
   string, a safe-area-clamped normalized and pixel layout rect
   (`clampedToSafeArea` when offsets or size were adjusted), and an
   enter / hold / exit opacity envelope (inactive frames are opacity
   `0`). Oversized boxes shrink into the safe rectangle.

3. Specs and frame states use lexicographic JSON key order and rewind
   to identical bytes. Identical evaluator inputs produce byte-
   identical encodings twice. Unknown kinds, empty names, inverted
   time windows, and non-finite geometry are rejected with a stable
   `DataGraphicException`.

## Consequences

- `packages/studio_motion_fx/lib/` stays zero `dart:io`. New
  `lib/src/data_graphics/` sources contain no `0x7fff…` or `1 << 63`
  literals. The only `studio_motion_fx.dart` change is one appended
  `export 'src/data_graphics/data_graphics.dart';`.
- This is a specification and evaluation engine. It does not rasterize
  a graphic, composite over a frame, or wire chrome into the default
  workbench (reserved for Increment 17.05).
- Independent verification after isolated replay of
  `/workspace/studio-p17-data-graphics` @
  `8d74cabf82bc05ef112019b1dbccd6041143ffd4` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **198/198** (existing 182
    + 16 new `data_driven_graphics_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_motion_fx/lib/src/data_graphics/`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
