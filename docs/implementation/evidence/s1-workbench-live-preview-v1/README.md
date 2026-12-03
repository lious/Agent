# Evidence — Increment 4.98 workbench live preview

Base: `38cd58ae88e66baffba06883d8841514d7058538`
ADR: `docs/adr/0381-workbench-live-preview.md`
Spec: `docs/studio/spec/s1-workbench-live-preview-v1.md`

## What landed

A deterministic Linux/Web live preview for already-admitted LUT
filters (strength + before/after split), dissolve / incomingLuma
transitions (official s8f endpoints, invert, softness clamp, no
dissolve fallback), caption-style overlays (4.5:1 contrast and
title/action/style safe-area audit), and opacity / transform2d /
gainDb hold-or-linear keyframe curves. The program monitor, inspector,
and playhead are linked through `StudioWorkbenchController`. Chrome
motion collapses to 0 ms under reduced motion. Program-motion preview
never autoplays. I-055 paper/ink theme is not overwritten. Honesty
badges are retained. FoundationApp is not rewritten.

## Verification

- `flutter analyze packages/studio_editor_ui packages/studio_prefab_assets`
  — No issues found (`flutter-analyze-editor-ui.log`)
- New official tests: 32 UI, 0 SDK, 0 document
  (`flutter-test-live-preview.log`) — All tests passed
- Targeted regression (`StudioWorkbenchShell`, 4.72–4.95 panels,
  editing-bay theme/components/motion, product chrome, visual
  language, creation hub, I-055, semantic tree, prefab library)
  plus the 32 new tests: 188 passed (156 existing + 32 new) in
  `flutter-test-targeted.log`
- New and modified live-preview libraries have no `import 'dart:io'`
  (`dart-io-check.log`)

## Frozen leftovers

Counts stay `0/62/12/13`. XD counts stay `0/8/1/1`.
`task-status.json`, `foundation_app_test.dart`, and LICENSE.core were
not modified. I-025 / I-055 / I-061 / I-008 were not marked complete.
`user_version` stays 9. InversePatch stays `restoreSnapshot`.
`TRANSFORM_ANIMATION_NOT_IMPLEMENTED` was not rewritten.
