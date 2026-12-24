# UI Batch 50：曲线编辑器与玩法演示宿主最后 3 处 `IconButton` 显式 `>=48×48dp` 触控与语义收口（纯文档规划 R1）

## 1. 背景与实码锚点（基线 `a334744e`）
- 全量扫描 `packages/studio_editor_ui/lib/*.dart`（排除 `studio_editor_ui.dart` barrel，且计入 UI Batch 49 已覆盖的 `desktop_workbench_shell.dart` `12/12` 与 `export_rail_taskbar.dart` `5/5`）后，全包仅余 **2 个文件共 3 处** `IconButton` 尚未显式声明 `>=48×48dp` 触控约束（其余所有非 barrel 文件均已声明 `EditingBayTokens.minTouch` / `minTouchLogicalPx` / `kStudioMinTouchTargetSize`）：
  1. `packages/studio_editor_ui/lib/bezier_curve_editor_card.dart`（2 处）：
     - `:180` `Key('motion-undo')`（已有 `tooltip: '撤销曲线编辑'`，缺显式 `BoxConstraints`）；
     - `:186` `Key('motion-redo')`（已有 `tooltip: '重做曲线编辑'`，缺显式 `BoxConstraints`）。
  2. `packages/studio_editor_ui/lib/play_presentation_host.dart`（1 处）：
     - `:263` `Key('play-host-back')`（缺显式 `BoxConstraints` 且缺中文无障碍 `tooltip`）。

## 2. 方案对比与选型
- **方案 A（推荐）**：
  1. 为 `bezier_curve_editor_card.dart` 的 `motion-undo` / `motion-redo` 与 `play_presentation_host.dart` 的 `play-host-back` 补齐显式 `constraints: const BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)`；
  2. 为 `play-host-back` 补齐中文无障碍 `tooltip: '返回'`；
  3. 本批合入后，非 barrel 范围 `packages/studio_editor_ui/lib/*.dart` 的全部 `IconButton` 达成 **100% 显式 `>=48×48dp` 触控收口**。
- **方案 B（放弃）**：仅依赖主题默认最小点击热区——在桌面紧凑密度下无法提供显式约束与单测可验证性。

## 3. 严格先红后绿 TDD 验收计划（仅限云端 Linux 本机组件单测口径）
- 新增 `packages/studio_editor_ui/test/workbench/ui_batch50_bezier_and_play_host_touch_20261224_test.dart`（仅用 `package:material_ui/material_ui.dart`）：
  - **T1（`BezierCurveEditorCard` 撤销/重做按钮显式 `>=48×48dp`）**：在 `1280×800` 与 `390×844` 下渲染 `BezierCurveEditorCard`，验证 `motion-undo`、`motion-redo` 显式 `BoxConstraints` 与渲染尺寸均 `>=48×48dp`、零溢出，且保持原有中文 `tooltip`；
  - **T2（`PlayPresentationHost` 返回按钮显式 `>=48×48dp` 与中文 `tooltip`）**：在 `1280×800` 与 `390×844` 下渲染 `PlayPresentationHost`（剧组/剧本杀模式），验证 `play-host-back` 显式 `BoxConstraints` 与渲染尺寸 `>=48×48dp`、`tooltip == '返回'`、零溢出，且点击触发 `onBack` 回调；
  - **T3（既有相关单测回归）**：联合回归 `packages/studio_editor_ui/test/` 中既有曲线编辑器与玩法宿主测试。

## 4. 边界与诚实口径声明
- 仅改 `bezier_curve_editor_card.dart`、`play_presentation_host.dart` 与新增测试；与 UI Batch 49、XD10 Batch 43、Caption Batch 21、PEC G48 **完全零文件重叠**；零触碰 barrel、`workbench_editing_bay_theme.dart`、跨端协议、schema v9/v10、`studio_document`/`studio_sdk`/`studio_peer_*`/`native/`、`apps/`、`LICENSE.core`、`docs/implementation/` 与冻结测试；不引入 `Color(0x`/`package:flutter/material.dart`/`showDialog`/`AlertDialog`/`dart:io`/`dart:ffi`/`DateTime.now`/`Timer.`。
- 验证口径：仅限云端 Linux 本机组件单测与静态分析，未完成六端真机验收。

## 5. 编码阶段 TDD 实测留证（仅限云端 Linux 本机口径）
- **严格先红（RED）**：先写 `ui_batch50_bezier_and_play_host_touch_20261224_test.dart`，未改生产代码前实测 `RUNTIME_RED_EXIT=1`（`+0 -2`：T1 失败于 `motion-undo` 缺显式 `minWidth >= 48dp`、T2 失败于 `play-host-back` 缺显式 `minWidth >= 48dp`）。
- **最小实现转绿（GREEN）与回归**：
  - `bezier_curve_editor_card.dart` 补齐 `motion-undo` / `motion-redo` 显式 `EditingBayTokens.minTouch` 约束；
  - `play_presentation_host.dart` 补齐 `play-host-back` 显式 `EditingBayTokens.minTouch` 约束与 `tooltip: '返回'`；
  - `dart analyze`：`bezier_curve_editor_card.dart` 与 `ui_batch50` 测试 **`No issues found!`**；`play_presentation_host.dart` 仅含基线 `374981d6` 既有 1 条 `unnecessary_non_null_assertion`（`:339:53`），**0 新增诊断**；
  - `flutter test --no-pub --concurrency=1`：`ui_batch50`（2）+ `motion_fx_authoring_test`（9）+ `play_explicit_device_register_test`（2）+ `play_catchup_joiner_test`（4）共 **`17/17 All tests passed!`**；`B50_DIFF_PURITY=0_HITS`。
