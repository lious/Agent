# UI Batch 48：极矮横屏（`844×390`）`ProTimelineEditor` 26px 底部溢出修复（纯文档规划 R1）

## 1. 背景与实码锚点（基线 `4851807b`）
- 承接 `@啾啾` 在 UI Batch 47 复测中记录的横屏缺口：在 `844×390`（及 `< 515px` 极矮视口）下，`DesktopWorkbenchShell` 即使不打开 `_Cheatsheet`，整页仍报既有 **`A RenderFlex overflowed by 26 pixels on the bottom`**。
- 实码定位：`packages/studio_editor_ui/lib/pro_timeline_editor.dart:167–250`（`_buildTimeline`）已在 `LayoutBuilder(builder: (context, box))` 内，但其 `Column(key: const Key('pro-timeline-editor'))` 固定堆叠了水平工具栏（约 `48px`，`:178`）+ 标尺行（`height: 24`，`:232`）+ 可选提示文本 + `Expanded(ListView)`（`:247`）。当 `_TimelineDock` 在 `844×390` 仅分配给 `ProTimelineEditor` 约 `46px` 可用高度时，固定头 `72px - 46px = 26px` 直接触发底部 `RenderFlex` 溢出。

## 2. 方案对比与选型
- **方案 A（推荐）**：仅改 `packages/studio_editor_ui/lib/pro_timeline_editor.dart` 的 `_buildTimeline`：
  - 当 `box.maxHeight >= 96`（常规桌面/平板/竖屏）：保持现有 `Column` + `Expanded(ListView)` 布局 100% 不变，确保 `pro_timeline_test.dart` 及所有既有桌面测试零回归；
  - 当 `box.maxHeight < 96`（如 `844×390` 极矮横屏）：改为 `ListView(key: const Key('pro-timeline-editor'))` 顺序承载工具栏、标尺（保留 `Key('workbench-ruler')`）、可选 `editMessage` 与轨道行，彻底消除 `RenderFlex` 溢出且保持所有操作与轨道可滚动可达。
- **方案 B（放弃）**：改动 `desktop_workbench_shell.dart` 的 `dockHeight` 比例或隐藏工具栏——会压缩预览区且与 UI Batch 47 改动文件重叠，风险更高。

## 3. TDD 验收计划（严格先红后绿，仅限云端 Linux 本机组件单测口径）
- 新增 `packages/studio_editor_ui/test/workbench/ui_batch48_short_landscape_timeline_overflow_20261219_test.dart`（仅用 `package:material_ui/material_ui.dart`）：
  - **T1（844×390 整页零溢出）**：在 `844×390` 挂载 `DesktopWorkbenchShell`，验证 `tester.takeException() == null`，`pro-timeline-editor` 与 `workbench-ruler` 均可见且不溢出；
  - **T2（844×390 + `_Cheatsheet` 打开零溢出）**：在 `844×390` 打开快捷键速查浮层，验证整页零溢出且 `_Cheatsheet` 卡片尺寸收敛在视口内；
  - **T3（常规 1280×800 与 `pro_timeline_test.dart` 回归）**：验证常规视口仍保持原有布局并联合跑通 `pro_timeline_test.dart`（17/17）与 `compact_responsive_drawer_20261219_test.dart`（4/4）。

## 4. 边界与诚实口径声明
- 仅改 `packages/studio_editor_ui/lib/pro_timeline_editor.dart` 与新增测试；零触碰 `desktop_workbench_shell.dart`（与 UI Batch 47 零文件重叠）、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_document`/`studio_sdk`/`studio_peer_*`/`native/`、`apps/`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；不引入 `package:flutter/material.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`dart:io`/`dart:ffi`/`DateTime.now`/`Timer.`。
- 验证口径：仅限云端 Linux 本机组件单测与静态分析，未完成六端真机验收。

## R2 严格先红后绿 TDD 证据（云端 Linux 本机）

1. **基线**：`5570fa73`（已含 Caption Batch 20 与 UI Batch 47），分支 `art/ui-batch48-short-landscape-timeline-overflow-code-20261219`（`push=DISABLED`）。
2. **先红（RED）**：新增 `packages/studio_editor_ui/test/workbench/ui_batch48_short_landscape_timeline_overflow_20261219_test.dart`（T1–T3），改码前运行 `flutter test --no-pub`，实测 `RUNTIME_RED_EXIT=1`：T1 与 T2 在 `844×390` 下均命中 `A RenderFlex overflowed by 26 pixels on the bottom.`，T3（`1280×800`）通过。
3. **转绿（GREEN）与回归**：
   - `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：在 `_buildTimeline` 的 `LayoutBuilder` 中，常规视口（`box.maxHeight >= 96`）保持原 `Column` + `Expanded(ListView)` 不变；极矮视口（`box.maxHeight < 96`）使用 `SingleChildScrollView(key: const Key('pro-timeline-editor'))` 包裹 `Column(mainAxisSize: MainAxisSize.min)` 顺序承载工具栏、标尺（`Key('workbench-ruler')`）、可选 `editMessage` 与轨道行（较 `ListView` 懒加载更能保证标尺与轨道在紧凑视口下立即可检索且零溢出）；
   - `dart analyze` 改动文件与新测试 `No issues found!`；
   - `flutter test --no-pub --concurrency=1`：`ui_batch48`（3/3）+ `pro_timeline_test`（17/17）+ `compact_responsive_drawer`（4/4）+ `ui_batch47`（3/3）共 **`27/27 All tests passed!`**；
   - 静态与边界门禁：`B48_PURITY_GATE=0_HITS`、`B48_BOUNDARY_GATE=0_HITS`；
   - 验证口径：仅限云端 Linux 本机组件单测与静态分析，未完成六端真机验收。
