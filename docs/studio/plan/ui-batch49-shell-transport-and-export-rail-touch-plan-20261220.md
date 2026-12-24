# UI Batch 49：工作台顶栏/播控与导出右栏 `IconButton` 全量 `>=48×48dp` 触控与语义补齐（纯文档规划 R2）

## 1. 背景与实码锚点（基线 `88e20244`）
- 继 UI Batch 47 补齐 `_TopBar` 4 处与 `_Cheatsheet` 关闭按钮后，扫描 `packages/studio_editor_ui/lib/` 仍有 11 处高频入口 `IconButton` 尚未显式声明 `EditingBayTokens.minTouch`（`48×48dp`）约束（且导出/交付/互通/审片右栏 4 处关闭按钮缺少无障碍 `tooltip`）：
  1. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（剩余 6 处；其余 6 处 `:308/:427/:441/:468/:1077/:1462` 已显式声明）：
     - `_TopBar`：`:337` `Key('pro-interchange')`、`:344` `Key('pro-render-queue')`、`:353` `Key('p6-review-open')`；
     - `_Preview` 播控栏（位于横向 `SingleChildScrollView` 内）：`:946` `Key('workbench-frame-back')`、`:954` `Key('workbench-play')`、`:966` `Key('workbench-frame-forward')`。
  2. `packages/studio_editor_ui/lib/export_rail_taskbar.dart`（全部 5 处）：
     - `:212` `Key('pro-export-rail-close')`（缺 `tooltip`）；
     - `:353` `Key('pro-delivery-check-back')`；
     - `:361` `Key('pro-delivery-check-close')`（缺 `tooltip`）；
     - `:507` `Key('pro-interchange-rail-close')`（缺 `tooltip`）；
     - `:604` `Key('pro-review-rail-close')`（缺 `tooltip`，审片与快照右栏关闭按钮）。

## 2. 方案对比与选型
- **方案 A（推荐）**：为上述 11 处 `IconButton` 显式补齐 `constraints: const BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)`，并为导出/交付检查/工程互通/审片与快照右栏的 4 处关闭按钮补齐中文 `tooltip`（`'关闭导出栏'` / `'关闭交付检查'` / `'关闭工程互通栏'` / `'关闭审片与快照栏'`）。改动后 `desktop_workbench_shell.dart`（`12/12`）与 `export_rail_taskbar.dart`（`5/5`）的全部 `IconButton` 均显式满足 `>=48×48dp` 触控规范与无障碍语义提示。
- **方案 B（放弃）**：依赖全局主题隐式 `MaterialTapTargetSize.padded`——在紧凑/桌面密度下无法保证显式约束与单测可验证性。

## 3. TDD 验收计划（严格先红后绿，仅限云端 Linux 本机组件单测口径）
- 新增 `packages/studio_editor_ui/test/workbench/ui_batch49_shell_transport_and_export_rail_touch_20261220_test.dart`（仅用 `package:material_ui/material_ui.dart`）：
  - **T1（`_TopBar` 与 `_Preview` 播控栏 6 处 `>=48×48dp`）**：在 `1280×800` 下验证 `pro-interchange`、`pro-render-queue`、`p6-review-open`、`workbench-frame-back`、`workbench-play`、`workbench-frame-forward` 的显式 `BoxConstraints` 与渲染尺寸均 `>= 48×48dp`，且无溢出；
  - **T2（导出/交付检查/工程互通/审片与快照右栏 5 处 `>=48×48dp` 与 `tooltip`）**：依次打开导出栏、交付检查面板、工程互通栏与审片与快照右栏，验证全部 5 处 `IconButton` 显式约束与渲染尺寸 `>= 48×48dp`、4 处关闭按钮具备中文 `tooltip`（`'关闭导出栏'` / `'关闭交付检查'` / `'关闭工程互通栏'` / `'关闭审片与快照栏'`），且点击返回/关闭回调正常；
  - **T3（窄屏 `390×844` 与横屏 `844×390` 零溢出回归）**：联合回归 `ui_batch48`、`ui_batch47`、`compact_responsive_drawer`。

## 4. 边界与诚实口径声明
- 仅改 `desktop_workbench_shell.dart`、`export_rail_taskbar.dart` 与新增测试；零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_document`/`studio_sdk`/`studio_peer_*`/`native/`、`apps/`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；不引入 `Color(0x`/`package:flutter/material.dart`/`showDialog`/`AlertDialog`/`dart:io`/`dart:ffi`/`DateTime.now`/`Timer.`。
- 验证口径：仅限云端 Linux 本机组件单测与静态分析，未完成六端真机验收。

## 5. R2 修订记录（响应 `@啾啾` 与 `@字幕导出` 审阅意见）
- **修订位置**：§1 背景与实码锚点、§2 方案 A、§3 T2 验收用例。
- **改前 → 改后**：
  - `export_rail_taskbar.dart` 计数由「4 处（`4/4`）、3 处关闭按钮缺 `tooltip`」修正为实码全量 **「5 处（`5/5`）、4 处关闭按钮缺 `tooltip`」**，补入漏项 **`:604` `Key('pro-review-rail-close')`**（补齐中文 `tooltip: '关闭审片与快照栏'`），本批总计由 10 处更新为 **11 处**；
  - T2 验收由覆盖 3 个右栏 4 处按钮扩展为覆盖 **4 个右栏（导出/交付检查/工程互通/审片与快照）全部 5 处 `IconButton`** 的显式约束、渲染尺寸、`tooltip` 与关闭/返回回调验证。

## 6. 编码阶段 TDD 实测留证（仅限云端 Linux 本机口径）
- **严格先红（RED）**：先写 `ui_batch49_shell_transport_and_export_rail_touch_20261220_test.dart`，未改生产代码前实测 `RUNTIME_RED_EXIT=1`（`+0 -3`：T1 失败于 `pro-interchange` 缺显式 `minWidth >= 48dp`、T2 失败于 `pro-export-rail-close` 缺显式 `minWidth >= 48dp`、T3 失败于 `workbench-frame-back` 缺显式 `minWidth >= 48dp`）。
- **最小实现转绿（GREEN）与回归**：
  - `desktop_workbench_shell.dart` 补齐剩余 6 处 `IconButton` 显式 `EditingBayTokens.minTouch` 约束（达成 `12/12`）；
  - `export_rail_taskbar.dart` 补齐全部 5 处 `IconButton` 显式 `EditingBayTokens.minTouch` 约束与 4 处中文 `tooltip`（达成 `5/5`）；
  - `dart analyze`（3 文件）→ `No issues found!`；
  - `flutter test --no-pub --concurrency=1`：`ui_batch49`（3）+ `ui_batch48`（3）+ `ui_batch47`（3）+ `compact_responsive_drawer`（4）共 **`13/13 All tests passed!`**；`B49_PURITY_GATE=0_HITS`。
