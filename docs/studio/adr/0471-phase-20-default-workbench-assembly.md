# ADR 0471 — Phase 20 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 20.05

## Context

Increments 20.01–20.04 delivered Web-safe contracts for a dialogue
cleanup and mastering-chain planner with an FFmpeg 7.1.5 `-af`
filter-chain E2E, a scene-cut detector and shot-split planner
(`SceneCutDetectorPlanner` / `SceneCutDetectorPlan`, kept distinct
from the earlier barrel-exported `SceneCutSplitPlanner`) with a
real slice E2E, a timeline health / conflict diagnostics analyzer
with a lossless reversible auto-fix preview, and a multi-deliverable
variant matrix planner. The default workbench needed honest entry
points on the same clean assembly pattern used in Phase 18
(ADR 0461) and Phase 19 (ADR 0466), without adding a new inspector
tab, introducing `dart:io` on Web, or overflowing desktop or
compact shells.

## Decision

1. **混音 tab** — `DialogueCleanupPresetId` exposes
   `podcast_close_mic` (播客近讲麦), `interview_room_reverb`
   (访谈室内混响), `outdoor_wind_rumble` (户外风噪隆隆), and
   `broadcast_voiceover` (播出旁白). `DialogueCleanupPlanner`
   plans a deterministic dirty close-mic fixture (LUFS −12,
   true peak −0.5 dBTP, noise floor −40 dB, rumble −4 dB,
   sibilance excess +6 dB) and reports estimated SNR / rumble /
   sibilance improvement plus the compiled FFmpeg `-af` graph.
   The interview preset includes `afftdn`; outdoor rumble
   reduction exceeds the podcast preset; broadcast true-peak
   stays at or below the −0.85 dBTP guard. This is a planner
   preview; it does not spawn FFmpeg inside the workbench.

2. **动效 tab** — `SceneCutConfig` lists `fast_cut_music_video`,
   `standard_editorial`, and `conservative_long_take`.
   `SceneCutDetectorPlanner` scores a deterministic 9.000 s /
   30 fps fixture with hard-cut pulses at 2000 / 4500 / 7000 ms
   and, under `standard_editorial`, reports those three
   `hardCut` timestamps, four shot durations (2000 / 2500 /
   2500 / 2000 ms), and the FFmpeg slice-plan summary.
   `conservative_long_take` keeps fewer cuts than standard
   editorial on the same samples. Controller state is named
   `detector*` so it does not collide with the earlier Phase 9
   `sceneCutNote` / `sceneCutResult` / `sceneCutSplitPlan`
   fields. The planner does not spawn FFmpeg.

3. **Left Project / Media pane (预制 tab)** —
   `TimelineAutoFixPlanner` inspects a deterministic snapshot
   that contains a 40 ms micro-gap, an out-of-range keyframe, an
   orphan keyframe, a caption past the program end, a blank
   caption, an empty track, and an unreferenced asset. The
   panel shows a 0–100 health-score badge, issue counts by
   `error` / `warning` / `info`, and a lossless reversible
   auto-fix preview covering micro-gap close, keyframe clamp /
   prune, subtitle-end trim, empty-caption removal, and empty-track
   removal. The media-pane header remains wrapped in a
   `Flexible` + `SingleChildScrollView` (Phase 19) so the
   additional readout cannot overflow the 1600×1100 assembly
   viewport. This is a dry-run preview; it does not mutate the
   open project.

4. **渲染队列 / 导出交付 dialog** — `DeliverableMatrixSpec`
   lists `global_social_pack` (12 variants),
   `client_review_plus_clean` (2 variants), and
   `broadcast_multilang_pack` (5 variants).
   `DeliverableMatrixPlanner` reports expanded deliverable
   count, estimated batch size / render time, and a
   Markdown checklist (`# Deliverable Matrix Plan`). The
   planner does not encode. This increment does **not** add a
   new inspector tab.

Phase 20 controller state is named `cleanup*` / `detector*` /
`health*` / `matrix*` so it does not collide with existing
Phase 6, 9, 10, 17, 18, or 19 fields.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 20 panels are engine demos driven by deterministic
  fixtures; they do not run FFmpeg, mutate the open timeline, or
  encode a deliverable.
- Directed workbench + persistence regression, package tests,
  Python guardrails, and Web / Linux debug builds were observed
  as follows (2026-12-04, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence
    suite (`test/workbench`, `test/professional`, `test/prefab`,
    the Phase 10–20 assembly tests, `proxy_prerender_workbench_test.dart`,
    `qa_erase_workbench_panel_test.dart`, and
    `ai_workbench_action_ui_test.dart`, including the four new
    20.05 assembly tests): **243/243**, zero RenderFlex overflow
    at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 20.05 diff found no new `dart:io` imports
  under `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`
  (the two pre-existing editor_ui imports in `studio_editor_ui.dart`
  and `resource_preservation_panel.dart` are unchanged) and no
  JS-unsafe int64-max literals (`0x7fff…` / `1 << 63`). Redlines
  held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`, XD
  `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
