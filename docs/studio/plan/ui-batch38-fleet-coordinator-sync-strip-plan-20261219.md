# UI Batch 38：`ComputeSessionFleetCoordinatorSyncReport` 页内接入 `CrossDeviceFleetDiagnosticsStrip`（纯文档规划）

> **状态**：纯文档规划（基线 `ef7191bd`，`feat/studio-foundation-20261125`；齐 4/4 ✅ 审阅通过前零代码、不推送）。  
> **流程**：`brainstorming`（方案对比与边界收敛）→ `writing-plans`（细粒度 TDD 实施计划）→ 自审修正（R1）→ 四方审阅 4/4 ✅ → `test-driven-development` 严格 RED → GREEN 编码 → `verification-before-completion` 云端 Linux 本机独立复测。

---

## 1. 背景与接入目标

XD10 Batch 35（`ef7191bd`）已在 `packages/studio_peer_ui/lib/compute_session_fleet_remediation_coordinator_bridge.dart` 交付 `ComputeSessionFleetCoordinatorSyncReport`、`ComputeCoordinatorPeerSyncRecord`、`ComputeCoordinatorSyncOutcome` 与 `ComputeCoordinatorOfflineTrigger`，打通了处置执行报告向同会话调度器 `ComputeSessionCoordinator` 的下线同步与在途任务重平衡/本地回退闭环。

本批次将该同步报告增量接入 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock`，在既有「车队摘要（Batch 35）→ 处置计划（Batch 36）→ 执行报告（Batch 37）」之后补齐第四段「调度器同步结果（Batch 38）」，全部页内呈现、零弹窗、`EditingBayTokens` 高对比深色工作台、`>= 48×48dp` 触控目标。

---

## 2. 方案对比（Brainstorming）

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
|---|---|---|---|---|
| **方案 A（推荐）** | 在 `CrossDeviceFleetDiagnosticsStrip` 增量新增可选 `coordinatorSyncReport` / `initiallySyncExpanded` / `onInspectJob`；在 `CrossDeviceDiagnosticsData` 新增可选 `fleetCoordinatorSyncReport` 并升级 Dock 四选一挂载 | 零破坏兼容；车队诊断四段状态在同一页内卡片完整对齐，便于直接比对 `sourceReportDigest`/`sourcePlanDigest`/`sourceSummaryDigest` 三重摘要一致性；`supportedStripCount` 维持 `11` 不变；零触碰 barrel | 需保持单文件内各区块私有 builder 清晰隔离与稳定 Key 契约 | **采用** |
| **方案 B** | 新建独立 `CrossDeviceFleetCoordinatorSyncStrip` 并将 Dock `supportedStripCount` 升至 `12` | 单文件较短 | 割裂处置执行与调度重平衡的因果链路，并破坏既有 `supportedStripCount == 11` 断言 | 放弃 |

---

## 3. 公开契约与视觉/交互设计

### 3.1 `CrossDeviceFleetDiagnosticsStrip`（`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`）
- **新增可选构造参数**（全部可选，零破坏既有调用方）：
  - `final ComputeSessionFleetCoordinatorSyncReport? coordinatorSyncReport;`（默认 `null`）
  - `final bool initiallySyncExpanded;`（默认 `false`，并在 `didUpdateWidget` 同步外部变化）
  - `final ValueChanged<String>? onInspectJob;`（默认 `null`；纯只读 UI 意图回调，供用户点选重平衡/本地回退作业 `jobId` 时上层定位，组件本身不修改调度器）
- **新增稳定 Key**：
  - `syncSectionKey = Key('cross-device-fleet-sync-section')`
  - `syncToggleKey = Key('cross-device-fleet-sync-toggle')`
  - `syncFilterAllKey = Key('cross-device-fleet-sync-filter-all')`
  - `syncFilterRebalancedKey = Key('cross-device-fleet-sync-filter-rebalanced')`
  - `syncFilterFallbackKey = Key('cross-device-fleet-sync-filter-fallback')`
- **状态、诚实锁与三重摘要一致性**：
  1. **全空退化**：`summary == null && remediationPlan == null && executionReport == null && coordinatorSyncReport == null` 时维持既有 `WorkbenchStateView.empty`。
  2. **独立同步视图**：前三者均为空且 `coordinatorSyncReport != null` 时展示 `仅调度同步视图` 徽章，同时永久保留 `直接 RTC 不可用（托管网络策略）` 与 `仅限云端 Linux 本机验证` 诚实锁。
  3. **会话重建强提示**：当 `coordinatorSyncReport.sessionRebuildRequired == true` 时，显式展示 `调度会话需重建（未静默清空）` 错误色徽章（`EditingBayTokens.statusError`）。
  4. **三重摘要 fail-closed 一致性告警**：
     - 若 `executionReport != null && coordinatorSyncReport.sourceReportDigest != executionReport.reportDigest` → `执行报告摘要不匹配（非当前执行报告）`；
     - 若 `effectivePlan != null && coordinatorSyncReport.sourcePlanDigest != effectivePlan.planDigest` → `计划摘要不匹配（非当前处置计划）`；
     - 若 `summary != null && coordinatorSyncReport.sourceSummaryDigest != summary.summaryDigest` → `摘要不匹配（非当前车队快照）`。
  5. **汇总指标**：展示 `新下线: N`（`offlinedPeerCount`）、`已离线: N`（`alreadyOfflinePeerCount`）、`未注册: N`（`unknownPeerCount`）、`重平衡作业: N`（`totalRebalancedJobCount`）、`本地回退: N`（`totalLocalFallbackJobCount`）、`同步摘要 <12位>`（`syncDigest`）以及 `生效隔离节点`（`activeQuarantinedPeerIds` 按既有字典序渲染）。
  6. **节点同步明细（`records`）**：严格保持 `coordinatorSyncReport.records` 确定性顺序；`>= 48×48dp` 展开/收起按钮 + 筛选胶囊（`全部` / `含重平衡` / `含本地回退`）；触发原因文案（`quarantined`→`隔离触发`、`evictedStale`→`过期驱逐`）；结果文案（`markedOfflineAndRebalanced`→`已下线并重平衡`、`markedOfflineNoActiveJobs`→`已下线（无在途作业）`、`alreadyOffline`→`原本已离线`、`peerNotInCoordinator`→`调度器未登记`）；展示 `rebalancedJobIds` 与 `fallbackToLocalJobIds`（提供 `onInspectJob` 时每个作业按钮满足 `>= 48×48dp`，零弹窗）。

### 3.2 `CrossDeviceDispatchDiagnosticsDock`（`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`）
- `CrossDeviceDiagnosticsData` 新增可选字段 `final ComputeSessionFleetCoordinatorSyncReport? fleetCoordinatorSyncReport;`（默认 `null`），纳入 `hasAnyArtifact`。
- 条件挂载升级为四选一：`d.fleetSummary != null || d.fleetRemediationPlan != null || d.fleetExecutionReport != null || d.fleetCoordinatorSyncReport != null`，透传 `coordinatorSyncReport: d.fleetCoordinatorSyncReport`。
- `supportedStripCount` 维持 **`11`** 不变。

---

## 4. 严格边界与禁止项

- 全量 `package:material_ui/material_ui.dart` + `Color(EditingBayTokens.*)`，所有交互触控 `>= 48×48dp`，零弹窗、零 `dart:io`/`dart:ffi`/`studio_sdk` barrel/`Color(0x...)`/`DateTime.now`/`Timer.`。
- 零触碰 `studio_editor_ui.dart` barrel、`packages/studio_peer_ui/`、`packages/studio_document/`、`packages/studio_sdk/`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与任何关闭项。
- 仅限云端 Linux 本机 widget 测试验证口径，不宣称六端真机验收或直接 RTC 可用。

---

## 5. TDD 与验证计划（齐 4/4 后执行）

1. **严格 RED → GREEN**：先新建 `packages/studio_editor_ui/test/cross_device_fleet_coordinator_sync_strip_20261219_test.dart`（T1–T4）确认 `RED_EXIT=1` 后实现库代码：
   - **T1**：全空维持 `WorkbenchStateView.empty`；完整端到端（Aggregator → Planner → Executor → Bridge）同步报告在 `390×844` 与 `1280×800` 下零溢出渲染全部汇总计数、`syncDigest` 前 12 位、`调度会话需重建（未静默清空）` 与诚实锁；
   - **T2**：确定性保序、`>= 48×48dp` 展开与 `全部`/`含重平衡`/`含本地回退` 筛选、触发/结果文案与 `>= 48×48dp` `onInspectJob` 回调；
   - **T3**：独立 `coordinatorSyncReport` 渲染 `仅调度同步视图`；三重摘要（`sourceReportDigest` / `sourcePlanDigest` / `sourceSummaryDigest`）不匹配时 fail-closed 显式告警；
   - **T4**：`CrossDeviceDispatchDiagnosticsDock` 仅传 `fleetCoordinatorSyncReport` 时正常挂载并维持 `supportedStripCount == 11`。
2. **门禁与回归**：T4 静态门禁 `STATIC_GATE_0_HITS`；`dart analyze` 0 issues；`flutter test --no-pub` 7 套件（Batch 38/37/36/35 + P0-A + `WorkbenchStateView` + `EditingBayTokens` 一致性）全绿。

---

## 6. 自审清单与 R1 修正记录

- **接口核验（已逐行对照 `ef7191bd` 源码）**：已核实 `ComputeSessionFleetCoordinatorSyncReport`、`ComputeCoordinatorPeerSyncRecord`、`ComputeCoordinatorSyncOutcome`（4 枚举）与 `ComputeCoordinatorOfflineTrigger`（2 枚举）全部字段与方法签名。
- **R1 自审修正**：
  1. 补齐了三重摘要一致性校验（同时覆盖 `sourceReportDigest`、`sourcePlanDigest`、`sourceSummaryDigest`），确保四段链路任一环错配都能在 UI 层 fail-closed 告警；
  2. 明确 `onInspectJob` 仅为只读定位意图回调，避免 UI 组件反向持有或修改 `ComputeSessionCoordinator`；
  3. 明确 `sessionRebuildRequired == true` 徽章文案强调「未静默清空」，与 Batch 35 诚实契约保持一致。

---

## 7. R2 编码与云端 Linux 本机实证记录（2026-12-19 Asia/Shanghai）

- **TDD 先红后绿**：先新建 `packages/studio_editor_ui/test/cross_device_fleet_coordinator_sync_strip_20261219_test.dart`（T1–T4），运行确认 `RED_EXIT=1`；随后完成 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock` 增量接入，测试全绿（4/4）。
- **静态门禁**：`dart:io` / `dart:ffi` / `package:studio_sdk/studio_sdk.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `\bDialog\b` / `showModalBottomSheet` / `DateTime.now` / `Timer.` → **`STATIC_GATE_0_HITS`**。
- **静态分析**：`dart analyze` 3 份新增/修改 `.dart` 文件 → **No issues found!**。
- **7 套件回归**：`flutter test --no-pub` 覆盖 Batch 38 / 37 / 36 / 35 + P0-A + `WorkbenchStateView` + `EditingBayTokens` 一致性 → **26/26 All tests passed!**。
- **边界复核**：零触碰 `studio_editor_ui.dart` barrel、`packages/studio_peer_ui/`、`studio_document/`、`studio_sdk/`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；仅限云端 Linux 本机 widget 测试口径。
