# UI Batch 51 纯文档规划 R1：补齐 `studio_editor_ui` 非 barrel 全包最后 2 处 `IconButton` 无障碍中文 `tooltip`

## 1. 基线与范围（基于最新主线 `a3ae8cff`）
全量扫描 `packages/studio_editor_ui/lib/`（不含 barrel `studio_editor_ui.dart` 与主题文件 `workbench_editing_bay_theme.dart`）实测：除 UI Batch 50 已覆盖的 `play_presentation_host.dart:263` 外，全包仅剩最后 **2** 处 `IconButton` 缺失 `tooltip`：
1. `packages/studio_editor_ui/lib/closed_items_entry_shell.dart:502`：`Key('closed-cut-transition-close')`（`Icons.close`，外层已有 `ConstrainedBox(minWidth: min, minHeight: min)`）；
2. `packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart:412`：`Key('inspector-speed-curve-point-$i-delete')`（`Icons.remove_circle_outline`，外层已有 `SizedBox(width: 48, height: 48)`）。

## 2. 方案 A（最小可逆增量，100% 收口非 barrel 全包 `IconButton` 无障碍提示）
- `closed_items_entry_shell.dart:502`：`IconButton(key: const Key('closed-cut-transition-close'), ...)` 补充 `tooltip: '关闭页内转场区'`；不改变任何已关闭项边界与现有文案/布局。
- `inspector_speed_curve_editor.dart:412`：`IconButton(key: Key('inspector-speed-curve-point-$i-delete'), ...)` 补充 `tooltip: '删除控制点'`；不改变变速曲线锁定/点数约束逻辑，不触碰 I-007 变速嵌套关闭项。

## 3. 严格先红后绿 TDD 计划（齐 4/4 后实施，仅限云端 Linux 本机口径）
- 新增测试 `packages/studio_editor_ui/test/workbench/ui_batch51_final_iconbutton_tooltips_20261224_test.dart`：
  - **T1**：渲染 `ClosedCutTransitionInlineStrip`（`1280×800` 与 `390×844`），断言 `closed-cut-transition-close` 具备非空中文 `tooltip == '关闭页内转场区'`、渲染尺寸 `>=48×48dp`、零溢出且点击触发 `onClose`。
  - **T2**：渲染 `InspectorSpeedCurveEditor`（`1280×800` 与 `390×844`，含 3 个控制点），断言每个 `inspector-speed-curve-point-$i-delete` 具备非空中文 `tooltip == '删除控制点'`、渲染尺寸 `>=48×48dp`、零溢出且点击可删除非锁定多余控制点。
- **回归与门禁**：`dart analyze` 0 新增诊断；`flutter test --no-pub --concurrency=1` 运行 `ui_batch51` + 既有 `closed_items` / `inspector_speed_curve` 测试全绿；diff 零硬编码 `Color(0x...)`、零 `package:flutter/material.dart`、零弹窗、零 `dart:io`/`dart:ffi`/`DateTime.now`/`Timer.`。

## 4. 自审与零重叠边界
- 与 UI Batch 50、Caption Batch 22、Audio Batch 2、PEC G48、XD10 **完全零文件重叠**；
- 零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、跨端协议、字幕导出/烧录、音频域、`apps/`、`native/`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- 诚实声明：仅限云端 Linux 本机组件单测口径，未完成六端真机验收。

## 5. 编码阶段 TDD 实测留证（仅限云端 Linux 本机口径）
- **严格先红（RED）**：先写 `ui_batch51_final_iconbutton_tooltips_20261224_test.dart`，未改生产代码前实测 `RUNTIME_RED_EXIT=1`（`+0 -2`：T1 失败于 `closed-cut-transition-close` 缺 `tooltip`、T2 失败于 `inspector-speed-curve-point-0-delete` 缺 `tooltip`）。
- **最小实现转绿（GREEN）与回归**：
  - `closed_items_entry_shell.dart:502` 补齐 `tooltip: '关闭页内转场区'`；
  - `inspector_speed_curve_editor.dart:412` 补齐 `tooltip: '删除控制点'`；
  - `dart analyze`（3 文件）→ **`No issues found!`**；
  - `flutter test --no-pub --concurrency=1`：`packages/studio_editor_ui` 目录下 `ui_batch51`（2）+ `inspector_speed_curve_editor_20261217`（7）+ `windows_web_platform_ux_20261219` 全绿，仓库根目录下 `closed_items_entry_shell_test`（7/7）全绿；`B51_DIFF_PURITY=0_HITS`。
