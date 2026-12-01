# Evidence — Increment 4.95 four-zone editing-bay workbench shell

Base: `0e2d1526478d80ed3d24efaaadb6f7c16c8807e8`
ADR: `docs/adr/0378-studio-workbench-shell.md`
Spec: `docs/studio/spec/s1-studio-workbench-shell-v1.md`

## What landed

`StudioWorkbenchShell` / `EditingBayWorkbench` is an independently
mountable high-contrast dark four-zone editing bay (transport, media
and prefab rail, program monitor, inspector, multi-track timeline).
It reuses the Increment 4.90 theme, hosts the Increment 4.92 prefab
browser and the twelve 4.72–4.89 panels, and wires 12D list
alternatives through `SemanticTree`. FoundationApp is not rewritten.

## Verification

- `flutter analyze packages/studio_editor_ui` — No issues found
  (`flutter-analyze-editor-ui.log`)
- New official tests: 14 UI, 0 SDK, 0 document
  (`flutter-test-workbench-shell.log`) — All tests passed
- Targeted regression (4.72–4.90 panels, editing-bay theme/components
  /motion, product chrome, visual language, creation hub, I-055,
  semantic tree, prefab library): 126 passed, plus the 14 new tests,
  140/140 in `flutter-test-targeted.log`
- New libraries have no `import 'dart:io'` (`dart-io-check.log`)

## Frozen leftovers

Counts stay `0/62/12/13`. XD counts stay `0/8/1/1`.
`task-status.json`, `foundation_app_test.dart`, and LICENSE.core were
not modified. I-025 / I-055 / I-061 / I-008 were not marked complete.
