# Slice M43 Plan R1: WorkbenchProgramMonitor 剪映式深色监看区与无障碍打磨

- **日期**：2026-12-31
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m43-program-monitor-polish-20261231` · `art/m43-program-monitor-polish-20261231`
- **基线**：`origin/feat/studio-foundation-20261125`（最新主线基线 `4a58b590`）
- **状态**：代码 R2 完成（纯 RED `M43_PURE_RED_EXIT_CODE=1` → GREEN `No issues found!` + 3 文件串行回归 `13/13 All tests passed!`，待 4/4 独立只读复测）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余总清单）**：
  6. 时间线预览与导出一致 PEC
  7. 美术设计与商业化 UI 工作台
  8. 音频/字幕/跨端三条专项线收口
  9. 六端全量可视化交互测试
- **本切片推进项**：直接推进 **组 B 第 7 项（美术设计与商业化 UI 工作台）**，聚焦四区剪辑台中央监看区 `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`（`WorkbenchProgramMonitor`），落实 2026-12-01 与 2026-12-24 剪映（CapCut / Jianying）深色监看区、安全框、缩放与无障碍交互对齐（注：产品壳真实帧合成仍归 `program_compositor_monitor.dart`，本切片仅打磨 schematic LUT/转场监看面板，不宣称 PEC 达成）。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/studio_workbench_monitor.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（沿用既有 6 条 import），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色监看区对齐**：
  1. **100% 兼容既有构造与全部既有 Key**：完整保留 `WorkbenchProgramMonitor({super.key, required this.controller})` 构造签名及全部既有 Key，并在 `WorkbenchProgramMonitor` 上静态公开 `monitorKey`（`workbench-program-monitor`）、`overlayKey`（`workbench-monitor-overlay`）、`honestyMonitorKey`（`live-preview-honesty-monitor`）、`timecodeKey`（`workbench-timecode`）、`safeTitleKey`（`workbench-safe-title`）、`safeActionKey`（`workbench-safe-action`）、`zoomLabelKey`（`workbench-monitor-zoom-label`）、`zoomSliderKey`（`workbench-monitor-zoom`）。
  2. **剪映深色抗锯齿承载与纯内联交互**：外层监看容器升级为 `Material(clipBehavior: Clip.antiAlias)` + `EditingBayTokens` 令牌，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `honestyMonitorKey`（`live-preview-honesty-monitor`）、`timecodeKey`（`workbench-timecode`）与 `zoomLabelKey`（`workbench-monitor-zoom-label`）3 处动态状态面补齐 `Semantics(liveRegion: true)`。
  4. **统一传输/画幅/安全框开关语义与触控热区**：`_Btn` 传输按钮与画幅比 / 标题安全框 / 动作安全框开关统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)`（既有 Key 留在交互控件本体上），并确保桌面与移动端全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **6 项永久诚实锁与零时钟确定性摘要**：在 `WorkbenchProgramMonitor` 静态公开 `permanentHonestyLocks`（`schematicPreviewOnly=true`、`burnsCaptionsIntoFrame=false`、`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`previewExportConsistent=false`）及零时钟 `buildDeterministicMonitorSummary(StudioWorkbenchController controller)`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/studio_workbench_monitor_m43_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-m43-program-monitor-polish.md`（本规划文档）

与已合入主线 `4a58b590` 及在途切片（A31 `47d03758` / 快捷键 `554e5464` / 素材箱低高度修复 `0e1205ed`）**零文件冲突**；不触碰 `program_compositor_monitor.dart`、字幕导出、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部既有 Key 兼容 + 静态公开 Key + 外层 `Material(clipBehavior: Clip.antiAlias)` + 3 处 `Semantics(liveRegion: true)` 验证。
- **T2**：标题安全框 / 动作安全框 / 画幅比切换开关暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 触控热区，点击后 `selected` 状态同步切换。
- **T3**：6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicMonitorSummary` 幂等性验证。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗。
- **T5**：静态 Web-safe、零新增 import、红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 `Clip.antiAlias` / `MergeSemantics` / 6 项诚实锁守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/studio_workbench_monitor_m43_20261231_test.dart`（新增）
  2. `test/workbench/creation_hub/creation_hub_inline_actions_and_tokens_20261219_test.dart`
  3. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@美术设计` | `docs/plans/2026-12-31-slice-m43-program-monitor-polish.md` 全文 | 无（新建文档） | 基于主线 `4a58b590` 初版规划 R1：对齐剪映深色监看区、`Material(clipBehavior: Clip.antiAlias)`、3 处 `liveRegion`、`MergeSemantics`、`>=48×48dp` 热区、6 项诚实锁与 T1–T5 矩阵 | 初版提审（待 4/4 R1 审查） |
| 2026-12-31 | R2 | `@美术设计` | `lib/studio_workbench_monitor.dart`、`test/studio_workbench_monitor_m43_20261231_test.dart`、`docs/plans/2026-12-31-slice-m43-program-monitor-polish.md` | R1 规划齐 4/4 通过前零代码改动 | 按纯 RED (`M43_PURE_RED_EXIT_CODE=1`) → GREEN 完成 8 组公开静态 Key、`Material(clipBehavior: Clip.antiAlias)`、3 处 `liveRegion`、`MergeSemantics`、`>=48×48dp` 热区、6 项诚实锁与零时钟摘要；`flutter analyze --no-pub` 零告警，3 文件串行回归 `13/13 All tests passed!` | 代码提审（待 4/4 独立只读复测） |
