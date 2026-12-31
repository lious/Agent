# Slice X34 Plan R1: CrossDeviceProjectHandoffPanel 剪映式深色跨端交接向导与无障碍打磨

- **日期**：2026-12-27
- **负责助手**：`@跨端`
- **工作区 / 分支**：`/workspace/studio-x34-handoff-panel-polish-20261227` · `kuaduan/x34-handoff-panel-polish-20261227`
- **基线**：`origin/feat/studio-foundation-20261125`（本地共享基线 `3b841f31`）
- **状态**：规划 R1（纯文档，零 `.dart` 改动；齐 4/4 审查通过前不编码）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **组 B（其余总清单）**：时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。
- **本切片推进项**：直接推进 **组 A 第 3 项（跨端工程互通与归档）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（跨端专项线收口）**，打磨 `DevicePairingPanel` 主壳直挂的三步跨端交接向导 `CrossDeviceProjectHandoffPanel`。

## 二、目标与剪映（CapCut / Jianying）交互对齐
- 对 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨。
- **零新增 import**（沿用既有 9 条 import），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色内联交互对齐**：
  1. **100% 兼容既有构造与全部 14 枚既有静态 Key**：仅追加可选 `VoidCallback? onSummaryCopied`；完整保留 `panelKey`、`readinessBannerKey`、`refreshKey`、`applyUnpackedButtonKey`、`dismissUnpackedButtonKey`、`applyUnpackedSuccessKey`、`applyUnpackedErrorKey`、`jumpToRelinkButtonKey`、`statusBadgeKey`、`quickJumpKey`、`copySummaryKey`、`copiedBadgeKey`、`stepTabKey`、`stepCardKey` 以及 3 条永久中文 `honestyLocks`。
  2. **剪映式深色抗锯齿表面**：外层向导壳体、状态横幅、三步卡片与解包接管结果卡片统一升级为 `Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayTokens` 深色配色 / `BorderRadius.circular(EditingBayTokens.cardRadius)`，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `statusBadgeKey`（4 态跨端就绪徽章）、`readinessBannerKey`（就绪摘要横幅）、`copiedBadgeKey`（复制摘要反馈）、`applyUnpackedSuccessKey`（解包接管成功）与 `applyUnpackedErrorKey`（解包接管失败）补齐 `Semantics(liveRegion: true)`。
  4. **统一按钮与步骤标签语义及触控热区**：3 枚步骤切换标签（`1. 同会话算力` / `2. 路径与重连` / `3. 归档与校验`）、`refreshKey`、`quickJumpKey`、`copySummaryKey`、`applyUnpackedButtonKey`、`dismissUnpackedButtonKey`、`jumpToRelinkButtonKey` 统一包裹 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)` 与 `>=48×48dp`（`EditingBayTokens.minTouch`）触控热区（无回调时 `refreshKey` 保持 `enabled: false`）。
  5. **6 项结构化永久诚实锁与零时钟摘要**：静态公开 `static const List<String> permanentHonestyLocks`（`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`i023Closed=false`、`physicalDeviceVerified=false`），由其驱动零时钟 `buildDeterministicHandoffSummary(...)`（保留既有全部字段与顺序），零 `DateTime.now`/`Timer.`；复制摘要同步触发 `onSummaryCopied?.call()`，并在切步、刷新、解包接管/放弃及 `didUpdateWidget` 中输入变更时全路径无 `Timer.` 自动复位 `_copiedSummary = false`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/cross_device_project_handoff_panel_x34_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-x34-cross-device-handoff-panel-polish.md`（本规划文档）

与已合入（X33）及在途切片（C30 / M39 / A28 / B6 / U12）**零文件冲突**；不触碰字幕导出、音频 underrun、编辑器逆操作主路径、schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部 14 枚既有静态 Key 与 3 条中文 `honestyLocks` 兼容 + 外层 `Material(clipBehavior: Clip.antiAlias)` + `statusBadgeKey`/`readinessBannerKey`/`copiedBadgeKey`/`applyUnpackedSuccessKey`/`applyUnpackedErrorKey` `Semantics(liveRegion: true)`。
- **T2**：3 枚步骤标签、`refreshKey`（含 `onRefreshComputeSchedule == null` 时 `enabled: false`）、`quickJumpKey`、`copySummaryKey` 及解包接管按钮的 `MergeSemantics + Semantics(button, enabled, selected)` 验证。
- **T3**：6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicHandoffSummary` 幂等 + 剪贴板复制、`onSummaryCopied` 回调与多路无 `Timer.` 自动复位 `_copiedSummary`。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全部交互控件 `>=48×48dp`。
- **T5**：静态 Web-safe、零新增 import、红线（零 `dart:io`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）、`Clip.antiAlias` 与 6 项 `permanentHonestyLocks` 守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/cross_device_project_handoff_panel_x34_20261227_test.dart`（新增）
  2. `test/cross_device_project_handoff_panel_x17_20261225_test.dart`
  3. `test/cross_device_project_handoff_panel_x2_20261225_test.dart`
  4. `test/cross_device_shell_handoff_wiring_x3_20261225_test.dart`
  5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 七、4/4 规划审批、纯 RED → GREEN 实证与文档修改记录（R2）
- **4/4 只读审查通过记录**：`@啾啾`、`@美术设计`、`@字幕导出`、`@音频` 四方均已通过规划 R1（`7d17e513`，后于开工前无缝变基至新主线 `fe5e2165` → 未发布规划提交 `9bff3ac2`）。
- **纯 RED 实证（零 `lib/` 改动）**：先落盘 `test/cross_device_project_handoff_panel_x34_20261227_test.dart`，串行单跑 `X34_PURE_RED_EXIT_CODE=1`（精准报错缺失 `permanentHonestyLocks` 与 `onSummaryCopied`）。
- **GREEN 实证（云端 Linux 静态分析 + 串行 Flutter Widget 单测）**：
  - `flutter analyze --no-pub lib/cross_device_project_handoff_panel.dart test/cross_device_project_handoff_panel_x34_20261227_test.dart` → **`No issues found!`**；
  - 串行 5 文件回归（X34 `5` + X17 `5` + X2 `6` + X3 `5` + EditingBayTokens `3`）→ **`24/24 All tests passed!`**。
- **文档修改记录**：
  - **R1（2026-12-27）**：首次起草规划全文（基线 `3b841f31`），提请 4/4 只读审查。
  - **R2（2026-12-27）**：开工前变基至主线 `fe5e2165`，补录 4/4 审批记录、纯 RED → GREEN 实证与文档修改记录。

## 八、基于主线 `6560020c` 移植与复测实证（R3，2026-12-31）
- **移植工作区 / 分支 / 基线**：`/workspace/studio-x34-handoff-panel-polish-20261231` · `kuaduan/x34-handoff-panel-polish-20261231` · 基线 `6560020c`（与最新主线 `8644ed9c` 及在途 C32 / A30 / `timeline.audio.appendAsset` 零文件冲突；原 12-27 工作区 `/workspace/studio-x34-handoff-panel-polish-20261227` 原样保留未删）。
- **完整保留主线三项新增能力**：100% 保留 `5749ac56`（切换工程渲染队列隔离）、`a0305bd8`（`UnpackedArchiveAdoptTransaction` / `adoptUnpackedArchive` 事务性解包采用与三向根目录守卫）和 `577b941a`（解包采用接入后台任务中心及 `_applyingUnpacked` 忙碌禁用态）；`applyUnpackedButtonKey` / `dismissUnpackedButtonKey` 保留在 `FilledButton` / `OutlinedButton` 本体上（外层包裹 `MergeSemantics + Semantics(button: true, enabled: !_applyingUnpacked)`），确保上游 `tester.widget<FilledButton>(...)` 断言与无障碍语义双兼容；零新增 import（维持 `6560020c` 既有 10 条 import）。
- **纯 RED → GREEN 实证（云端 Linux 静态分析 + 串行 Flutter Widget 单测）**：
  - 纯 RED（零 `lib/` 改动）：`X34_PORT_PURE_RED_EXIT_CODE=1`；
  - GREEN：`flutter analyze --no-pub lib/cross_device_project_handoff_panel.dart test/cross_device_project_handoff_panel_x34_20261227_test.dart` → **`No issues found!`**；
  - 串行 5 文件回归（X34 `5` + `group_a_unpacked_archive_adopt_and_root_guard_20261230_test` `5` + `group_a_unpacked_archive_adopt_task_center_20261231_test` `11` + `workbench_panel_mounting_m4_20261225_test` `7` + EditingBayTokens `3`）→ **`31/31 All tests passed!`**。
  - **基线现状诚实备注**：主线 `8644ed9c` 上既有 `x17`/`x2`/`x3`/`x5` 4 份旧测试因上游给 `WorkbenchArchivePort.pack` 新增 `runtimeSourcePaths` 参数尚未同步旧桩导致基线即编译失败，`group_b_d7_render_queue_project_switch_20261229_test.dart` T9 在未改动主线 `8644ed9c` 上即存在 `pumpAndSettle timed out`（本切片严格守 3 文件边界，不越界改动这些文件）。
- **文档修改记录补充**：
  - **R3（2026-12-31）**：基于 `6560020c` 完成 X34 移植，保留上游 3 项事务性解包与任务中心能力，补录纯 RED → GREEN `31/31` 实证与基线现状说明。
