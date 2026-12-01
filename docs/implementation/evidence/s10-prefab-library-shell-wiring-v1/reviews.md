# Reviews — s10 prefab library shell wiring v1

## 1. Scope

Increment 4.94 wires the official 4.93 prefab pack into the 4.91
creation hub 「模板玩法」 section and the workbench left media drawer,
with apply / remove going through `DesktopWorkbenchSession` undo and
redo. Honesty badge: `code-layer prefab library shell wiring`.

## 2. Official leftovers (verbatim)

I-025 remainingAcceptance: 恢复最后durable编辑；导出通过I-024。

I-055, I-061, and I-035 stay planned. I-045 stays partial. Counts stay
0/62/12/13. XD counts stay 0/8/1/1.

## 3. Redlines / static-analysis

`flutter analyze packages/studio_prefab_assets packages/studio_editor_ui apps/studio_demo apps/studio_web` reported 0 issues.
New and regression Flutter tests: `studio_prefab_assets` 24/24;
`studio_editor_ui` 142/142 (4.94 wiring 3 + 4.91 unit/widget 24 + prefab panel 2 + 4.90 regression 113).
Python guardrails 4.94 / 4.93 / 4.92 / 4.91 all passed (4/4 each).
Official counts stay 0/62/12/13. XD counts stay 0/8/1/1.
I-055, I-061, and I-035 stay planned. LICENSE.core and user_version=9 are unchanged.
Weight files and build outputs were not committed.
`flutter build web --debug --output /tmp/studio-web-build-4.94` exited 0 and packed `packages/studio_prefab_assets/assets/prefab` (manifest, play-cover PNGs, LUTs). `flutter build linux --debug` exited 0 and packed the same prefab assets into the Linux debug flutter_assets tree.
