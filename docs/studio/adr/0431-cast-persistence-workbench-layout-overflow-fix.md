# ADR 0431 — Cast persistence workbench layout overflow fix

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 13.00

## Context

`cast_scenes_nle_persistence_test` ("shell restart restores saved project
without cross-draft leakage") failed with a 36 px vertical `RenderFlex`
overflow at `desktop_workbench_shell.dart` `_Preview` (the Column previously
around line 626). On the default 800×600 test surface, `_TimelineDock` treated
its `height` argument as the editor pane only and then stacked
`PlaybackPerfHudStrip`, proxy / pre-render and background-scheduler bars, the
editing toolbar, and a "时间线预制" label on top. That unbounded dock grew to
most of the shell, leaving `_Preview` about 68 px. Applying a prefab then
inserted `AppliedPrefabStatusBar` (one InputChip row) under the transport
controls and overflowed by 36 px. The failure was pre-existing relative to
Phase 12.05 and is independent of the four Phase 13 teammate packages.

## Decision

1. **Cap the timeline dock** to a tight height derived from the existing
   fraction (`0.28` compact / `session.timelineFraction` otherwise), clamped
   so the top bar (and optional media toolbar) plus a minimum upper stage
   remain visible, and never exceed `maxTimelineFraction`.
2. **Make the dock height-safe internally** — HUD, status bars, the prefab
   label, and `ProfessionalEditingToolbar` sit in a shrink-wrapped,
   max-half-height scroll view; `ProTimelineEditor` uses the leftover
   `Expanded` space instead of a second unbounded `(height - 40).clamp(120,
   480)` box.
3. **Defend `_Preview`** — applied-prefab chips, the mounted-template line,
   and the transport row are a shrink-wrapped, max-height-capped scroll
   column so a tight remaining height cannot overflow, without a 50/50 flex
   split that would shrink the canvas on roomy desktops.

No `dart:io` is added. `studio_audio_dsp`, `studio_motion_fx`,
`studio_nle_ops`, and `studio_document` are untouched.

## Consequences

- The 800×600 persistence reopen path no longer overflows when a prefab is
  restored. Keys for transport, applied prefabs, and timeline chrome stay in
  the tree (scrollable if tight), so existing workbench finders keep working.
- On tall desktop shells the dock is closer to the documented fraction
  instead of "fraction plus later-added bars", which returns space to the
  preview stage. Operators can still drag the timeline splitter within
  `minTimelineFraction` / `maxTimelineFraction`.
- The same test file's "mounted inspector changes pose" widget test now
  uses `NoSplash.splashFactory`, matching other workbench tests, so the
  known `ink_sparkle.frag` missing-asset flake does not fail the file on
  this runner. That test does not use the shell layout under repair.
