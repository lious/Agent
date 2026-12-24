# UI Batch 52 纯文档规划 R1：清零 `studio_editor_ui/lib/` 非 barrel 全包 9 处 `dart analyze` 警告与提示

## 1. 基线与实码锚点（基于最新主线 `bac8aaf4`）
在 `packages/studio_editor_ui` 执行 `dart analyze lib` 实测，排除 barrel（`studio_editor_ui.dart`）后全包仅剩最后 **9** 处诊断（1 warning + 8 info）：
1. `packages/studio_editor_ui/lib/play_presentation_host.dart:339:53`（1 warning，`unnecessary_non_null_assertion`）：`deviceId: deviceId!` 处 `deviceId` 已由上文 `!canRegister` 判非空，改为 `deviceId: deviceId`；
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart:883,933,955,977`（4 info，`deprecated_member_use`）：4 处 `DropdownButtonFormField` 的 `value:` 改为 `initialValue:`（零行为变化）；
3. `packages/studio_editor_ui/lib/shell_panel_host.dart:93,94`（2 info，`prefer_initializing_formals`）：构造函数参数 `nativePeerPanel`、`pairingIsWeb` 改为初始化形参 `this.nativePeerPanel`、`this.pairingIsWeb`；
4. `packages/studio_editor_ui/lib/workbench_session.dart:1310,1368`（2 info，`unnecessary_brace_in_string_interps`）：`${sourceDeltaUs}µs` / `${timelineDeltaUs}µs` 改为 `$sourceDeltaUsµs` / `$timelineDeltaUsµs`（注意确认 `µ` 不构成 Dart 标识符字符，或仅在 `dart analyze` 实测零诊断的前提下移除多余花括号）。

## 2. 方案 A（纯静默清零，严格零行为变更）
仅对上述 4 个非 barrel 文件的 9 处诊断做最小机械修正，不改任何公开 API、状态流转、布局结构、交互逻辑或跨端/字幕/音频接线；不触碰 barrel `studio_editor_ui.dart`。

## 3. TDD 与验证计划（齐 4/4 后实施，仅限云端 Linux 本机口径）
- **先红后绿门禁**：
  - RED：记录修改前 `dart analyze` 对 4 文件实测退出码非 0 / 报告 9 处诊断；
  - GREEN：修改后 `dart analyze` 对上述 4 文件返回 **`No issues found!`**（0 warning, 0 info）；
- **回归测试**（`flutter test --no-pub --concurrency=1`）：
  - `test/play_explicit_device_register_test.dart`
  - `test/play_catchup_joiner_test.dart`
  - `test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`
  - `test/workbench/ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`
  - `test/workbench/ui_batch49_shell_transport_and_export_rail_touch_20261220_test.dart`
  - `test/workbench/ui_batch50_bezier_and_play_host_touch_20261224_test.dart`

## 4. 自审与零重叠边界
- 与 UI Batch 51、PEC G48、以及在研字幕/音频/跨端批次 **完全零文件重叠**；
- 零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、跨端协议、字幕导出/烧录、音频域、`apps/`、`native/`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- 诚实声明：仅限云端 Linux 本机静态分析与组件单测口径，未完成六端真机验收。

## 5. 编码阶段先红后绿实测留证（仅限云端 Linux 本机口径）
- **严格先红（RED）**：未改生产代码前对 4 文件执行 `dart analyze` 实测 `ANALYZE_RED_EXIT=2`（`9 issues found`：1 warning + 8 info）。
- **最小实现转绿（GREEN）与回归**：
  - 4 文件 9 处诊断逐一机械清零；
  - `dart analyze`（4 文件及 `packages/studio_editor_ui/lib/` 全部非 barrel 文件）→ **`No issues found!`**；
  - `flutter test --no-pub --concurrency=1`：`play_explicit_device_register`（2）+ `play_catchup_joiner`（4）+ `main_shell_p0a_diagnostics_entrypoints_20261219`（4）+ `ui_batch46`（4）+ `ui_batch49`（3）+ `ui_batch50`（2）共 **`19/19 All tests passed!`**；`B52_DIFF_PURITY=0_HITS`。
