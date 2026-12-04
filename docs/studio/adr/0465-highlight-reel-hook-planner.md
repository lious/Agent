# ADR 0465 — Highlight reel hook planner and FFmpeg concat E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 19.02

## Context

Phase 19 targets multicam alignment, highlight editing, and delivery
budgets. Editors need a deterministic planner that can score candidate
intervals, pin a golden opening hook, order a short narrative arc, and
compile a validated FFmpeg `trim` / `atrim` / `concat` filter graph
that stays inside a hard duration budget. The work belongs in
`packages/studio_nle_ops` plus a throwaway E2E script under
`tools/local_render_ai/`. It must stay Web-safe in library and test
code (no `dart:io`, no dart2js-unsupported 64-bit integer literals),
must not claim a reserved ADR number in the originating clone, and
must not wire the default workbench (reserved for a later assembly
increment).

## Decision

1. **`HighlightReelConfig`** exposes three built-in presets via
   `builtInPresets` / `byId` / `forKind`, each with bilingual names
   and a golden-hook pin (max 3000 ms) enabled by default:

   - `tiktok_30s_hook` — 30 s budget, segments 1500–5000 ms,
     200 ms transition overlap
   - `youtube_shorts_60s` — 60 s budget, segments 2000–8000 ms,
     250 ms overlap
   - `trailer_90s_arc` — 90 s budget, segments 2500–12000 ms,
     300 ms overlap

   Four-dimensional signal weights default to audio energy 0.35,
   visual motion 0.30, subtitle / keyword 0.20, and manual star
   0.15. Illegal ranges and non-finite weights are rejected.

2. **`HighlightReelPlanner`** deterministically scores, merges, and
   ranks candidates, pins the highest hook (or falls back to the
   global top score), and orders selected segments
   `Hook → Build → Climax → CTA` inside the duration budget. The
   resulting `HighlightReelPlan` carries selected segments,
   coverage / budget utilization, a bidirectional source ↔ reel
   time map, and a compiled FFmpeg `trim` / `atrim` / `concat`
   filter graph. Canonical JSON is key-sorted and byte-stable. The
   planner itself does not spawn FFmpeg.

3. **`tools/local_render_ai/highlight_reel_e2e.sh`** (mode `100755`)
   synthesizes a 12 s fixture under `/tmp`, compiles a 6 s
   Hook → Build → Climax → CTA plan, executes the planner's filter
   graph with a real FFmpeg, and probes duration, A/V sync, and
   frame count before deleting the temporary directory. No media
   is written into the repository.

## Consequences

- `packages/studio_nle_ops/lib/` stays zero `dart:io`. New
  `lib/src/highlight_reel/` sources and
  `test/highlight_reel_planner_test.dart` contain no `0x7fff…` or
  `1 << 63` literals. The only `studio_nle_ops.dart` change is one
  appended `export 'src/highlight_reel/highlight_reel.dart';`.
- This increment does not wire chrome into the default workbench
  and does not alter the NLE inverse-operation main path.
- Independent verification after isolated replay of
  `/workspace/studio-p19-highlight-reel` @
  `925873434d85cfdd3f88bbedce0361221e442798` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_nle_ops`: 0 issues
  - `dart test packages/studio_nle_ops`: **169/169** (existing
    150 + 19 new `highlight_reel_planner_test.dart` cases)
  - `bash tools/local_render_ai/highlight_reel_e2e.sh`: **E2E OK**
    (FFmpeg 7.1.5; planned / target / container `6.000000 s`,
    video `5.966667 s`, audio `6.000000 s`, A/V delta
    `0.033333 s`, plan error `0.000000 s`, 180 frames,
    701872 bytes, 4 segments `hook,build,climax,cta`; workdir
    only under `/tmp`, repository working tree had no leftover
    media)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_nle_ops/lib/src/highlight_reel/` and
    `packages/studio_nle_ops/test/highlight_reel_planner_test.dart`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. Both source clones were left untouched.
