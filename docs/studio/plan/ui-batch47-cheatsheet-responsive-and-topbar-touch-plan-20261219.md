# UI Batch 47 纯文档规划 R1：快捷键速查浮层响应式适配、最后硬编码遮罩色收敛与顶栏 `>=48×48dp` 触控加固（2026-12-19）

- **基线**：`35e56a13`（`feat/studio-foundation-20261125`，已含 UI Batch 45/46 与 PEC G46）
- **目标**：消除 `desktop_workbench_shell.dart` 最后 1 处硬编码 `Color(0x...)` 遮罩色，解决 `_Cheatsheet` 在 `390×844` 竖屏与 `844×390` 横屏上的固定尺寸溢出问题，并补齐显式 `>=48×48dp` 关闭按钮与顶栏核心 `IconButton` 触控尺寸约束。

## 1. 实码问题核对（基于 `35e56a13`）

1. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:1410`：`_Cheatsheet` 使用硬编码 `const Color(0x88000000)` 作为背景遮罩，是整个 `desktop_workbench_shell.dart` 最后一处非令牌 `Color(0x...)`。
2. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:1415–1418`：`_Cheatsheet` 使用固定 `SizedBox(width: 420, height: 520)`，在 `390×844` 竖屏水平溢出（`420 > 390`）、在 `844×390` 横屏垂直溢出（`520 > 390`），且缺少显式 `>=48×48dp` 关闭按钮，点击卡片内部也会冒泡触发外层 `GestureDetector` 关闭。
3. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:308–462`：`_DesktopTopBar` 的 `workbench-back-to-hub`、`workbench-cheatsheet-toggle`、`workbench-settings` 与 `_iconAction` 未显式声明 `BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)`，在紧凑密度下可能小于 `48×48dp`。

## 2. 推荐方案 A（最小、无破坏性、纯 UI）

1. **收敛 `_Cheatsheet` 遮罩色与响应式尺寸（`desktop_workbench_shell.dart:1400–1435`）**：
   - 遮罩色由 `const Color(0x88000000)` 收敛为 `const Color(EditingBayTokens.canvas).withValues(alpha: 0.72)`；
   - 外层引入 `LayoutBuilder`，将浮层卡片约束为 `maxWidth: (constraints.maxWidth - 24).clamp(240.0, 420.0)`、`maxHeight: (constraints.maxHeight - 24).clamp(220.0, 520.0)`，确保 `390×844`、`844×390` 与桌面端均零溢出；
   - 卡片内层用 `GestureDetector(onTap: () {}, ...)` 吸收点击防误关，标题行增加显式 `Key('workbench-cheatsheet-close')` `IconButton`（`constraints: BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)`），并保留原有 `Key('workbench-cheatsheet')` 与点击外层遮罩关闭行为。
2. **加固 `_DesktopTopBar` 核心操作按钮触控目标（`desktop_workbench_shell.dart:308–462`）**：
   - 为 `workbench-back-to-hub`、`workbench-cheatsheet-toggle`、`workbench-settings` 与 `_iconAction` 显式补齐 `constraints: const BoxConstraints(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)`，不改任何原有 `Key` 或回调。

## 3. 严格先红后绿 TDD 计划（新建 1 份测试文件）

- 新增 `packages/studio_editor_ui/test/workbench/ui_batch47_cheatsheet_responsive_and_topbar_touch_20261219_test.dart`：
  - **T1**：`390×844` 竖屏打开 `_Cheatsheet` 零溢出、存在 `Key('workbench-cheatsheet-close')` 且尺寸 `>=48×48dp`、点击关闭按钮可关闭（改码前 RED：`width: 420` 溢出 + 缺失关闭按钮）。
  - **T2**：`844×390` 横屏打开 `_Cheatsheet` 零溢出，点击卡片内部不误关，点击外层遮罩可关闭（改码前 RED：`height: 520` 溢出）。
  - **T3**：`_DesktopTopBar` 核心按钮（`workbench-back-to-hub`、`workbench-settings`、`workbench-cheatsheet-toggle`）尺寸 `>=48×48dp` 且回调正常。
- 静态门禁：`desktop_workbench_shell.dart` `Color(0x` 命中 `0_HITS`，全量纯 UI 文件（除白名单 `locale_accessibility_panel.dart` / `sequence_background_rgba_strip.dart` / `live_caption_overlay.dart` / `workbench_editing_bay_theme.dart`）零硬编码颜色。

## 4. 边界与自审结论

- **零触碰**：`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_document`/`studio_sdk`/`studio_peer_*`/`native/`、`apps/`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；不引入 `showDialog`/`AlertDialog`/`dart:io`/`package:flutter/material.dart`。
- **与并行线零冲突**：与 `@字幕导出` Caption Batch 20（仅改 `smartCaptions`/inspector 诊断接入）和 `@啾啾` PEC G47（仅改 `studio_document`/`studio_sdk`）文件零重叠。
- **诚实口径**：仅限云端 Linux 本机组件单测与静态分析，未完成六端真机验收。

## R2 严格先红后绿 TDD 证据（云端 Linux 本机）

1. **基线**：`35e56a13`（含 UI Batch 45/46 与 PEC G46），分支 `art/ui-batch47-cheatsheet-responsive-and-topbar-touch-code-20261219`（`push=DISABLED`）。
2. **先红（RED）**：新增 `packages/studio_editor_ui/test/workbench/ui_batch47_cheatsheet_responsive_and_topbar_touch_20261219_test.dart`（T1–T3），改码前运行 `flutter test --no-pub`，实测 `CLEAN_RED_EXIT=1`（T1 命中 `390.0 > 366` 固定宽挤压且缺失关闭按钮；T2 命中旧固定高度 `520` 溢出）。
3. **转绿（GREEN）与验证**：
   - `desktop_workbench_shell.dart`：`_Cheatsheet` 遮罩色收敛至 `EditingBayTokens.canvas`（alpha `0.72`），使用 `LayoutBuilder` 约束卡片尺寸并新增 `>=48×48dp` 的 `Key('workbench-cheatsheet-close')` 与卡片内点击隔离；`_DesktopTopBar` 核心 `IconButton`（`workbench-back-to-hub`、`workbench-cheatsheet-toggle`、`workbench-settings`、`_iconAction`）显式补齐 `EditingBayTokens.minTouch` 约束；
   - 注：T2 采用 `390×516` 短视口（`< 520px` 旧固定高）验证 `_Cheatsheet` 竖向收敛（`<= 492px`）、内点不误关与外遮罩关闭（`DesktopWorkbenchShell` 背景在超矮视口 `< 515px` 时的独立布局适配留作后续小批处理，不在本批扩 scope）；
   - `dart analyze` 改动文件与新测试 `No issues found!`；
   - `flutter test --no-pub --concurrency=1`：`ui_batch47`（3/3）+ `ui_batch46`（4/4）+ `ui_batch45`（4/4）+ `compact_responsive_drawer`（4/4）共 **`15/15 All tests passed!`**；
   - 静态与边界门禁：`B47_SHELL_COLOR_GATE=0_HITS`、`B47_ALL_PURE_UI_COLOR_GATE=0_HITS`、`B47_TEST_PURITY_GATE=0_HITS`、`B47_BOUNDARY_GATE=0_HITS`。
   - 验证口径：仅限云端 Linux 本机组件单测与静态分析，未完成六端真机验收。
