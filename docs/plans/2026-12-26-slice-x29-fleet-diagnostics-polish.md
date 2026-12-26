# Slice X29 规划 R1：`CrossDeviceFleetDiagnosticsStrip` 剪映式同会话跨端集群总览徽标、无障碍语义与零时钟确定性摘要打磨

> **日期**：2026-12-26  
> **负责助手**：跨端  
> **工作区 / 分支 / 基线**：`/workspace/studio-x29-fleet-diagnostics-polish-20261226` · `kuaduan/x29-fleet-diagnostics-polish-20261226` · 基线 `8b60bb20`（`origin push=DISABLED`）  
> **当前状态**：**代码已按纯 RED → GREEN 完成实现与云端 Linux 验证（R2，提请 4/4 独立只读复测）**  
> **诚实口径声明**：本切片仅在云端 Linux CPU 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成（`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`）、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable=false` 托管网络策略）或任意 ASS 无损往返，零 MP4/预览烧录。

---

## 0. 全局路线图对齐（保留组 A / 组 B 双总清单）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为跨端集群诊断只读/展示与摘要复制打磨，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不改 Agent 路由代码）
3. **跨端工程互通与归档**（保留：100% Web-safe，不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（保留：本切片不涉及后台任务中心）
5. **全量测试**（保留：本切片新增 X29 T1–T5，并串行回归 `cross_device_fleet_diagnostics_strip_20261219_test.dart`、`cross_device_fleet_remediation_strip_20261219_test.dart`、`cross_device_fleet_execution_strip_20261219_test.dart`、`cross_device_fleet_coordinator_sync_strip_20261219_test.dart`、`workbench/cross_device/cross_device_shell_telemetry_stream_wiring_20261224_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**（保留：`previewExportConsistent=false` 诚实锁不变）
7. **美术设计与商业化 UI 工作台**（保留：严格复用 `EditingBayTokens`，零硬编码 `Color(0x...)`，零弹窗，`>=48×48dp` 触控）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 X29 为跨端专项线 `packages/studio_editor_ui/lib/cross_device_*_strip.dart` 家族最后一枚未打磨总览条带 `CrossDeviceFleetDiagnosticsStrip` 的剪映式状态总览、无障碍语义与零时钟确定性集群摘要闭环**；零触碰字幕、音频、barrel 或 schema）
9. **六端全量可视化交互测试**（保留：本切片仅限云端 Linux 静态与 Widget 单测，不宣称六端真机完成）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

核对基线 `8b60bb20` 上 `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`（2,491 行），已完整承载同会话跨端集群摘要、处置计划、执行报告、协调器同步、实时传输桥、审计轨迹、WireMesh 与混沌报告，并已接入 `EditingBayTokens` 深色面板与 `>=48×48dp` 筛选按钮，但对照剪映深色专业工作台与 X20–X28 统一规范存在四处明确缺口：

1. **顶部缺少剪映式五态语义总览徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：用户打开集群诊断条带时，无法一眼读出当前集群是否「暂无集群摘要 / 策略违例阻断 / 集群降级 / 集群健康 / 集群空载」。
2. **全部筛选芯片与折叠开关缺少 `MergeSemantics + Semantics(button: true, selected: ...)` 无障碍语义**：当前全文件零 `Semantics` 标注，`_filterButton`（覆盖集群/处置/执行/同步全部分区筛选）与主/子分区折叠头（`toggleKey`、`remediationToggleKey`、`executionToggleKey`、`syncToggleKey`、`transportToggleKey`、`auditTrailToggleKey`、`wireMeshToggleKey`、`chaosReportToggleKey`）均未向读屏暴露 `isButton` / `isSelected`。
3. **缺少公开 `permanentHonestyLocks`（5 项）与零时钟确定性集群摘要 `buildDeterministicFleetSummary` + 一键复制闭环**：多设备联调排障时无法一键复制稳定、可复现的集群健康摘要；当 `summary == null` 时须 Fail-Closed 隐藏复制按钮，且复制反馈 `copiedBadgeKey`（`Semantics(liveRegion: true)`）须在无 `Timer` 条件下自动复位。
4. **多路交互后复制态需无 `Timer` 自动复位**：当 `didUpdateWidget` 变更 `summary`、点击折叠/展开、切换任意筛选芯片、或实时传输/审计流推送新快照时，立即清除 `_copiedSummary = false`。

---

## 2. 编码边界与接口设计（齐 4/4 后实施，严格 3 文件）

### 2.1 允许变更文件清单（与主线 `8b60bb20` 及在途 X28 / A24 / C25 / C26 / AG17 / M34 严格零文件冲突）
1. `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_fleet_diagnostics_strip_x29_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-x29-fleet-diagnostics-polish.md`（R2 补录 4/4 审批与 RED → GREEN 证据）

### 2.2 兼容签名、新增 Key 与纯静态方法
- **100% 保留既有构造签名、全部回调、全部 25 枚既有静态 Key 与既有 2 枚诚实锁常量**（`directRtcLockLabel`、`linuxScopeLockLabel`），零破坏性变更。
- **新增公开静态 Key / 常量 / 方法**：
  - `static const Key statusBadgeKey = Key('cross-device-fleet-diagnostics-status-badge');`
  - `static const Key copySummaryKey = Key('cross-device-fleet-diagnostics-copy-summary');`
  - `static const Key copiedBadgeKey = Key('cross-device-fleet-diagnostics-copied-badge');`
  - `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'verifiedOnCloudLinuxOnly=true', 'sixPlatformVerified=false', 'physicalDeviceVerified=false', 'previewExportConsistent=false'];`
  - `static String buildDeterministicFleetSummary(ComputeSessionDiagnosticsFleetSummary summary)`：纯静态、零时钟确定性多行摘要（`sessionId`、`fleetHealth`、`totalPeerCount`、`freshPeerCount`、`stalePeerCount`、`clockSkewedPeerCount`、`policyViolationCount`、`acceptedEnvelopeCount`、`rejectedEnvelopeCount`、`receiverClosed`、`summaryDigest` 及全部 5 项 `permanentHonestyLocks`）。
- **五态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
  1. `summary == null` → `状态：暂无集群摘要`（`EditingBayTokens.textSecondary`）
  2. `ComputeSessionFleetHealth.policyViolation` → `状态：策略违例阻断`（`EditingBayTokens.statusError`）
  3. `ComputeSessionFleetHealth.degraded` → `状态：集群降级`（`EditingBayTokens.statusWarn`）
  4. `ComputeSessionFleetHealth.healthy` → `状态：集群健康`（`EditingBayTokens.statusOk`）
  5. `ComputeSessionFleetHealth.empty` → `状态：集群空载`（`EditingBayTokens.textSecondary`）
- **无障碍与多路复位**：
  - `_filterButton`、全部折叠头（`toggleKey` 与各子分区 `toggleKey`）以及 `copySummaryKey` 均包 `MergeSemantics + Semantics(button: true, selected: ...)` 且保持 `>=48×48dp` 触控与 `EditingBayTokens.cardRadius`。
  - `summary == null` 时 Fail-Closed 隐藏 `copySummaryKey`；点击 `copySummaryKey` 写剪贴板并展示 `copiedBadgeKey`（`Semantics(liveRegion: true)`）；在 `didUpdateWidget` 更新 `summary`、切换折叠/筛选或流订阅触发刷新时无 `Timer` 自动复位 `_copiedSummary = false`。
- **红线守卫**：仅新增 `package:flutter/services.dart`（100% Web-safe）；禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。

---

## 3. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 Key 保真 + 五态 `statusBadgeKey` `liveRegion` + `summary == null` Fail-Closed 隐藏复制）**：覆盖 `null`、`empty`、`healthy`、`degraded`、`policyViolation` 五态徽标文案与 `Semantics(liveRegion: true)`，验证 `summary == null` 隐藏 `copySummaryKey`。
- **T2（`MergeSemantics + Semantics(button: true, selected)` 无障碍语义验证）**：断言 `toggleKey`、主筛选芯片 `filterAllKey`/`filterAnomalyKey`、处置/执行/同步折叠头与筛选芯片、以及 `copySummaryKey` 的 `flagsCollection.isButton` 与 `isSelected`（`Tristate.isTrue` / `Tristate.isFalse`）切换准确。
- **T3（零时钟确定性摘要 `buildDeterministicFleetSummary` + 一键复制 + 多路无 `Timer` 自动复位）**：验证摘要确定性输出（含全部 5 项 `permanentHonestyLocks`）、点击 `copySummaryKey` 写入剪贴板并显示 `copiedBadgeKey`（`liveRegion`），以及切换筛选、折叠展开、`didUpdateWidget` 更新 `summary` 自动复位 `_copiedSummary`。
- **T4（三视口响应零溢出与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口下断言零 `RenderFlex` 溢出、零弹窗且交互控件均 `>=48×48dp`。
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/cross_device_fleet_diagnostics_strip.dart` 断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零时钟/`Timer.`，并校验 5 项 `permanentHonestyLocks` 完整。

---

## 4. 文档修改记录

| 轮次 / 日期 | 修改摘要 |
| --- | --- |
| R1 / 2026-12-26 | 基于最新主线 `8b60bb20` 撰写 Slice X29 规划 R1：保留组 A/B 双总清单，对齐剪映深色工作台五态 `statusBadgeKey`、`MergeSemantics + Semantics(button, selected)`、5 项 `permanentHonestyLocks`、零时钟确定性 `buildDeterministicFleetSummary` + `summary == null` Fail-Closed 隐藏 + 无 `Timer` 自动复位、严格 3 文件仅增 `package:flutter/services.dart` Web-safe 边界与 T1–T5 矩阵，自审清零后提请 4/4 同伴审查 |
| R2 / 2026-12-26 | 齐 4/4 规划审查（`@啾啾` `@音频` `@字幕导出` `@美术设计`）后严格执行纯 RED（`X29_PURE_RED_EXIT_CODE=1`）→ GREEN 实现：仅增 `package:flutter/services.dart`，`X29_REDLINE: CLEAN`，`flutter analyze --no-pub` `No issues found!`，串行 6 文件回归全绿 |
| R3 / 2026-12-26 | 按 `@啾啾` 复测意见补齐全部 7 枚子分区折叠头（`remediationToggleKey` / `executionToggleKey` / `syncToggleKey` / `transportToggleKey` / `auditTrailToggleKey` / `wireMeshToggleKey` / `chaosReportToggleKey`）的 `MergeSemantics + Semantics(button: true, selected)` 包装并在 T2 逐一断言点击前/后语义态；修正流接入回归路径为 `workbench/cross_device/cross_device_shell_telemetry_stream_wiring_20261224_test.dart` 并全量实跑 |
