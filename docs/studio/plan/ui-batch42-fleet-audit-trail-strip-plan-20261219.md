# UI Batch 42 纯文档规划 R1：`ComputeSessionFleetAuditTrail` 只读历史时间线接入 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock`

- **日期**：2026-12-19（UTC+8）
- **基线**：`5dd5a767`（`origin/feat/studio-foundation-20261125`，已合入 XD10 Batch 38 `9633b679` 与 UI Batch 40 `e4c6950e`）
- **分支**：`art/ui-batch42-fleet-audit-trail-strip-plan-20261219`（纯文档规划，零代码改动）
- **验证口径**：仅限云端 Linux 本机静态门禁、`dart analyze` 与 `flutter test --no-pub`；不宣称六端真机或直接 RTC 可用。

---

## 1. 背景与缺口

XD10 Batch 38 已在 `packages/studio_peer_ui/lib/compute_session_fleet_audit_trail.dart` 提供纯 Dart Web 安全的 `ComputeSessionFleetAuditTrail`（受限 FIFO 环形历史、跨周期差异 `ComputeSessionFleetCycleDelta`、`onEntryRecorded` 广播流与规范 `sha256` `trailDigest`），但产品壳 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock` 尚未接入该只读历史时间线，操作者在界面中仍只能看到最新单帧 `controlLoopSnapshot`，无法回溯历史隔离/恢复与接收端关闭跃迁。

---

## 2. 方案 A（推荐）：只读被动订阅 + 内联折叠审计时间线

不修改 `studio_peer_ui`、`studio_editor_ui.dart` barrel 或既有 `EditingBayTokens` 数值，在 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock` 上以向后兼容的可选参数只读接入：

### 2.1 `CrossDeviceFleetDiagnosticsStrip`（`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`）
- 新增可选只读参数：
  - `final ComputeSessionFleetAuditTrail? auditTrail;`
  - `final bool initiallyAuditTrailExpanded;`（默认 `false`）
- 新增静态测试锚点：
  - `static const Key auditTrailSectionKey = Key('cross-device-fleet-audit-trail-section');`
  - `static const Key auditTrailToggleKey = Key('cross-device-fleet-audit-trail-toggle');`
- 生命周期与纯只读约束：
  - 在 `initState` / `didUpdateWidget` 中被动订阅 `auditTrail?.onEntryRecorded`（仅触发 `setState` 刷新视图，绝不调用 `recordSnapshot`、`attachBridge`、`detachBridge` 或 `close`），并于 `didUpdateWidget` / `dispose()` 严格 `cancel()` 订阅；
  - 零 `Timer.`、零 `DateTime.now`、零弹窗（全量内联展开/收起）。
- 内联视觉层级（全量 `EditingBayTokens`）：
  - 折叠头最小触控区 `>= 48×48dp`（`EditingBayTokens.minTouch`），展示条数 `entries.length / maxEntries`、`totalRecordedCount`、`evictedCount`、异常计数（`rejectedSessionMismatchCount` / `nonMonotonicCycleCount` > 0 时用 `EditingBayTokens.statusWarn`，`isClosed` 时用 `EditingBayTokens.statusError`，正常用 `EditingBayTokens.statusOk`）以及 `trailDigest` 前 12 位；
  - 展开后按最新优先（逆序）展示受限历史条目，每条以 `Wrap`（保障 `390×844` 零溢出）呈现 `#sequenceIndex`、`cycle=${delta.currentCycleSequence}`、`isBaseline` / `!cycleSequenceMonotonic` / `receiverClosedTransition` / `loopDigestChanged`、新增隔离 `newlyQuarantinedPeerIds`、解除隔离 `clearedQuarantinedPeerIds` 与 `remediationActionCountDelta`；
  - 三大不可关闭诚实锁（`直接 RTC 不可用（托管网络策略）`、`仅限云端 Linux 本机验证`、`未完成六端真机验收`）维持常驻，零直连 RTC 开关。

### 2.2 `CrossDeviceDispatchDiagnosticsDock`（`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`）
- `CrossDeviceDiagnosticsData` 新增可选 `final ComputeSessionFleetAuditTrail? auditTrail;` 并纳入 `hasAnyArtifact`；
- 透传至 `CrossDeviceFleetDiagnosticsStrip(auditTrail: ...)`；当所有子字段与 `auditTrail` 均缺省时维持诚实空态；当仅传入 `auditTrail` 且其 `entries.isNotEmpty` 时，可按最新条目 `entries.last.snapshot` 自动派生只读展示所需的兜底快照，同时保持 `supportedStripCount` 与既有 11 项不变。

---

## 3. 严格先红后绿 TDD 矩阵（T1–T4）

新增 `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_audit_trail_strip_20261219_test.dart`（采用 `package:material_ui/material_ui.dart`）：
- **T1（纯静态历史展示与内联折叠）**：传入已记录多周期 `ComputeSessionFleetAuditTrail`（含新增隔离、解除隔离、接收端关闭跃迁），验证 `auditTrailSectionKey` / `auditTrailToggleKey`、`>= 48×48dp` 触控区、`trailDigest` 前缀、差异标签及零 `Dialog`；
- **T2（`onEntryRecorded` 实时推流与严格退订）**：挂载后向 `auditTrail` 实时写入新周期与跨会话拒绝条目，验证 UI 即时刷新（含 `rejectedSessionMismatchCount` 告警与新条目标签），卸载组件后再次写入不触发异常且不关闭外部 `auditTrail`；
- **T3（Dock 透传与空态/三大诚实锁）**：仅传 `auditTrail` 时 `CrossDeviceDispatchDiagnosticsDock` 正确挂载审计分区且三大诚实锁常驻，全空数据时保持诚实空态；
- **T4（`390×844` 窄屏零溢出与既有回归）**：紧凑手机视口下展开全部条目零溢出；全量回归 Batch 40 + 4 份既有 `cross_device_fleet_*_strip_20261219_test.dart`；静态门禁（零裸 `Color(0x` / `Dialog` / `showModalBottomSheet` / `dart:io` / `dart:ffi` / `studio_sdk` / `DateTime.now` / `Timer.`）**0 命中**，`dart analyze` **0 问题**。

---

## 4. 边界声明与 R1 自审记录

- **零触碰边界**：不改 `studio_editor_ui.dart` barrel、不改 `workbench_editing_bay_theme.dart`、不改 `studio_peer_ui`/`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- **R1 自审核对**：已对照 `5dd5a767` 逐一核实 `ComputeSessionFleetAuditTrail`、`ComputeSessionFleetAuditEntry`、`ComputeSessionFleetCycleDelta` 的全部公开字段名（`onEntryRecorded`、`trailDigest`、`totalRecordedCount`、`evictedCount`、`rejectedSessionMismatchCount`、`nonMonotonicCycleCount`、`newlyQuarantinedPeerIds`、`clearedQuarantinedPeerIds`、`remediationActionCountDelta`、`receiverClosedTransition`、`loopDigestChanged`、`cycleSequenceMonotonic`）与 `EditingBayTokens.statusOk`/`statusWarn`/`statusError` 符号名，零臆造接口。

## R2 严格先红后绿 TDD 编码实证（2026-12-19）
- 基线：`a75605d1`（`origin/feat/studio-foundation-20261125`），分支 `art/ui-batch42-fleet-audit-trail-strip-code-20261219`，`remote.origin.pushurl=DISABLED`。
- RED：先落盘 `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_audit_trail_strip_20261219_test.dart`（T1–T4，含采纳 `@字幕导出` 建议在 T2 跨会话拒绝后补录有效周期触发 `onEntryRecorded` 刷新），`flutter test --no-pub` 报缺参/缺 Key 失败（`CLEAN_RED_EXIT=1`）。
- GREEN：
  - `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`：新增可选 `auditTrail` / `initiallyAuditTrailExpanded` 与 `auditTrailSectionKey` / `auditTrailToggleKey`，被动订阅 `auditTrail.onEntryRecorded` 并在 `didUpdateWidget` / `dispose()` 严格退订（零写入/绑定/关闭外部实例），全量 `EditingBayTokens`、`>= 48×48dp` 触控区、`Wrap` 窄屏零溢出、零弹窗零计时器。
  - `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`：`CrossDeviceDiagnosticsData` 新增可选 `auditTrail`、`hasAnyArtifact` 纳入并将 `d.auditTrail` 透传给 `CrossDeviceFleetDiagnosticsStrip`，保持 `supportedStripCount == 11`、诚实空态与三大诚实锁常驻。
- 验收实证（仅限云端 Linux 本机口径）：
  - `dart analyze` 3 份目标 `.dart` 文件：`No issues found!`
  - 静态门禁（零 `dart:io`/`dart:ffi`/`package:flutter/material.dart`/`studio_sdk.dart`/`Color(0x`/`Dialog`/`showModalBottomSheet`/`DateTime.now`/`Timer.`）：`STATIC_GATE_0_HITS`
  - 全量 6 套跨端车队诊断条/Dock 回归测试（含 Batch 42 T1–T4 + Batch 40 + 4 套既有车队条测试）：`24/24 All tests passed!`
