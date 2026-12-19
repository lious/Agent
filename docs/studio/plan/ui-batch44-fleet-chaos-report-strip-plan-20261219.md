# UI Batch 44 纯文档规划 R1：`ComputeSessionFleetChaosReport` 只读混沌演练审计报告子区接入（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划（零代码改动），基于主线 `4116170e`（已合入 XD10 Batch 40 `f3632c32` 与 UI Batch 43 `4116170e`），提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 跨端）4/4 审阅。

## 1. 背景与现状核验（基于 `4116170e` 实码）
- `packages/studio_peer_ui/lib/compute_session_fleet_chaos_scenario_runner.dart`（XD10 Batch 40，`f3632c32`）已落地不可变只读报告 `ComputeSessionFleetChaosReport` 及其子模型 `ComputeSessionFleetChaosStepResult`、`ComputeSessionFleetChaosPeerSummary`：
  - 报告字段：`scenarioId`、`sessionId`、`peerIds`、`stepResults`（每步含 `stepIndex`、`kind`、`succeeded`、`affectedCount`、`note`）、`peerSummaries`（每节点含 `peerId`、`acceptedInboundFrameCount`、`rejectedInboundFrameCount`、`auditTotalRecordedCount`、`auditEvictedCount`、`auditTrailDigest`）、`meshSnapshot`（含路由/投递/丢弃/乱序冲刷计数与 `meshDigest`）、`meshClosedAfterRun`、`reportDigest`（64 位小写 SHA-256）；
  - 三大永久 `false` 诚实锁：`directRtcAvailable`、`sixPlatformVerified`、`previewExportConsistent`。
- 目前该不可变审计报告尚未接入 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock`，用户在工作台无法直接查看混沌演练每步通过率、节点接收/拒绝统计、资源回收状态（`meshClosedAfterRun`）与可复现摘要前缀。

## 2. 方案对比与选型
- **方案 A（选用）**：在 `CrossDeviceFleetDiagnosticsStrip` 内以纯内联可折叠只读子区接入可选 `chaosReport`（`ComputeSessionFleetChaosReport?`）与 `initiallyChaosReportExpanded`（默认 `false`），并在 `CrossDeviceDispatchDiagnosticsDock` 的 `CrossDeviceDiagnosticsData` 透传 `chaosReport`（`supportedStripCount` 保持 `11`）。
  - 严格被动只读展示外部传入的不可变快照：UI 侧**绝不调用** `ComputeSessionFleetChaosScenarioRunner.run(...)`，零 `Timer.` 轮询、零弹窗（无 `Dialog`/`showModalBottomSheet`）、全量使用 `Color(EditingBayTokens.*)` 与 `>= 48×48dp` 触控热区（`EditingBayTokens.minTouch`）。
  - 顶部汇总行展示：演练状态徽章（全部步进成功 `演练通过` / 存在失败步进 `存在失败步进`）、`scenarioId`、步进通过统计（`成功数/总步数`）、12 位 `reportDigest` 前缀、`meshClosedAfterRun` 资源回收状态徽章（`网已回收` / `网未关闭`），以及 `>= 48×48dp` 展开/收起按钮（`chaosReportToggleKey`）。
  - 展开态内联展示：节点汇总卡（`peerId`、接收/拒绝帧数、审计条数/淘汰数、12 位 `auditTrailDigest` 前缀）与有序步进结果列表（`#stepIndex`、`kind.name`、成功/失败状态、`affectedCount` 与 `note`）；空列表时走诚实 `WorkbenchStateView.empty`。
- **方案 B（否决）**：在工作台新增弹窗一键触发混沌演练 —— 违背零弹窗原则且让 UI 主动持有演练执行副作用，否决。

## 3. 涉及文件与严格边界
- **计划改动**：
  1. `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`（新增 `chaosReport`、`initiallyChaosReportExpanded`、`chaosReportSectionKey`、`chaosReportToggleKey` 与 `_buildChaosReportSection`）
  2. `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（`CrossDeviceDiagnosticsData` 新增可选 `chaosReport`、`hasAnyArtifact` 判定及透传）
  3. `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_chaos_report_strip_20261219_test.dart`（新增 T1–T4）
  4. `docs/studio/plan/ui-batch44-fleet-chaos-report-strip-plan-20261219.md`（编码完成后追加 R2 TDD 实证）
- **绝不触碰**：`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_peer_ui`/`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）、`native/` 与任何冻结测试。
- **静态门禁**：零 `dart:io` / `dart:ffi` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x` / `Dialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.` / `ComputeSessionFleetChaosScenarioRunner.run`。

## 4. 严格先红后绿 TDD 矩阵（仅限云端 Linux 本机组件单测口径）
- **T1（完整报告内联渲染与交互）**：用真实 `ComputeSessionFleetChaosScenarioRunner.run(...)` 产出报告传入 Strip，校验 `chaosReportSectionKey`、12 位 `reportDigest` 前缀、`演练通过`、`网已回收`、`>= 48×48dp` 展开按钮点击后呈现节点统计与步进明细，以及零 `Dialog`。
- **T2（存在失败步进 + 边界状态诚实呈现）**：构造含失败步进与拒绝帧的报告，校验切换为 `存在失败步进` 告警徽章、准确显示失败步进明细与 `auditTrailDigest` 前缀，且三大永久 `false` 诚实锁常驻。
- **T3（Dock 透传与空态诚实）**：`CrossDeviceDiagnosticsData()` 全空时不渲染混沌子区；仅传 `chaosReport` 时可独立渲染、`supportedStripCount == 11` 且常驻三大诚实锁（`直接 RTC 不可用（托管网络策略）`、`仅限云端 Linux 本机验证`、`未完成六端真机验收`）。
- **T4（`390×844` 手机窄屏零溢出与回归）**：窄屏展开态零布局溢出（`tester.takeException() == null`）、触控热区 `>= 48×48dp`；`dart analyze` 0 问题 + 全量 `cross_device_fleet*` 8 份组件套件全绿。

## 5. R1 自审记录与诚实边界
- 已对照 `4116170e` 中 `compute_session_fleet_chaos_scenario_runner.dart` 逐一核对全部公开字段与三大诚实锁，零臆造符号。
- 仅限云端 Linux 本机组件单测口径；不宣称六端真机验收、不宣称直接 RTC 可用或预览/导出一致。

## R2 严格先红后绿 TDD 编码实证（2026-12-19，基线 `4116170e`）

- **RED**：先落盘 `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_chaos_report_strip_20261219_test.dart`（T1–T4），运行 `flutter test --no-pub` 因缺失 `chaosReport`/`chaosReportSectionKey`/`chaosReportToggleKey` 稳定红灯（`CLEAN_RED_EXIT=1`）。
- **GREEN**：在 `cross_device_fleet_diagnostics_strip.dart` 与 `cross_device_dispatch_diagnostics_dock.dart` 接入纯被动只读混沌演练审计报告子区（不调用 `ComputeSessionFleetChaosScenarioRunner.run`、零弹窗、零 `Timer.`、全量 `EditingBayTokens`、`>= 48×48dp` 触控热区、`390×844` 窄屏零溢出）。
- **静态与只读门禁**：零 `dart:io`/`dart:ffi`/`package:flutter/material.dart`/`studio_sdk` barrel/`Color(0x`/`Dialog`/`showModalBottomSheet`/`DateTime.now`/`Timer.`/`ComputeSessionFleetChaosScenarioRunner.run` → **`STATIC_AND_READONLY_GATE_0_HITS`**。
- **云端 Linux 本机复测**：
  - `dart analyze`（3 份 `.dart` 文件）→ **`No issues found!`**；
  - Batch 44 单测（T1–T4）→ **`4/4 All tests passed!`**；
  - 全量 `cross_device_fleet*` 8 份组件套件回归 → **`32/32 All tests passed!`**。
- **口径**：仅限云端 Linux 本机组件单测口径；不宣称六端真机验收或直接 RTC 可用。
