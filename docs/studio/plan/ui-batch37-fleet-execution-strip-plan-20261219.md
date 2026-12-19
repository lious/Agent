# UI Batch 37：`ComputeSessionFleetRemediationExecutionReport` 页内接入 `CrossDeviceFleetDiagnosticsStrip`（纯文档规划）

> **状态**：纯文档规划（基线 `3bb10d50`，`feat/studio-foundation-20261125`；齐 4/4 ✅ 且 UI Batch 36 `2f3744c9` 合入主线前零代码、不推送）。  
> **流程**：`brainstorming`（方案对比与边界收敛）→ `writing-plans`（细粒度 TDD 实施计划）→ 自审修正（R1）→ 四方审阅 4/4 ✅ → `test-driven-development` 严格 RED → GREEN 编码 → `verification-before-completion` 云端 Linux 本机独立复测。

---

## 1. 背景与接入目标

XD10 Batch 34（`cd8e5579`）已在 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_executor.dart` 交付 `ComputeSessionFleetRemediationExecutionReport`、`ComputeFleetRemediationExecutionRecord` 与 `ComputeRemediationActionOutcome`，提供可审计的本地处置执行结果、隔离节点清单（`quarantinedPeerIds`）、会话接收器重建信号（`requiresRebuildCount`）及规范化 SHA-256 `reportDigest`。

结合产品原则（已在别处实现的功能直接接入产品壳页面、页内完成不新开弹窗、高对比深色工作台 `EditingBayTokens`、`>= 48×48dp` 触控目标），本批次将执行报告以只读状态视图增量接入 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock`，补齐“车队摘要（Batch 35）→ 处置计划（Batch 36）→ 执行结果与隔离清单（Batch 37）”的页内可视化闭环。

---

## 2. 方案对比（Brainstorming）

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
|---|---|---|---|---|
| **方案 A（推荐）** | 在 `CrossDeviceFleetDiagnosticsStrip` 增量新增可选 `executionReport` / `initiallyExecutionExpanded` / `onReleaseQuarantine`；在 `CrossDeviceDiagnosticsData` 新增可选 `fleetExecutionReport` 并升级 Dock 条件挂载 | 零破坏兼容；与车队摘要、处置计划同卡片页内展示，便于立即比对 `sourcePlanDigest`/`sourceSummaryDigest` 与隔离状态；`supportedStripCount` 维持 `11` 不变；零触碰 barrel | 单文件体积增加，需要清晰拆分私有 build 方法与明确 Key 契约 | **采用** |
| **方案 B** | 新建独立 `CrossDeviceFleetExecutionStrip` 并将 Dock `supportedStripCount` 升至 `12` | 单文件较小 | 割裂车队摘要/计划/执行三段上下文，且打破既有 `supportedStripCount == 11` 回归断言与多处入口测试 | 放弃 |

---

## 3. 公开契约与视觉/交互设计

### 3.1 `CrossDeviceFleetDiagnosticsStrip`（`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`）
- **新增可选构造参数**（全部可选，零破坏既有调用方）：
  - `final ComputeSessionFleetRemediationExecutionReport? executionReport;`（默认 `null`）
  - `final bool initiallyExecutionExpanded;`（默认 `false`，并在 `didUpdateWidget` 同步外部变化）
  - `final ValueChanged<String>? onReleaseQuarantine;`（默认 `null`；仅透出用户对指定隔离节点 `peerId` 的“解除隔离”意图回调，组件本身不直接修改执行器状态）
- **新增稳定 Key**：
  - `executionSectionKey = Key('cross-device-fleet-execution-section')`
  - `executionToggleKey = Key('cross-device-fleet-execution-toggle')`
  - `executionFilterAllKey = Key('cross-device-fleet-execution-filter-all')`
  - `executionFilterAppliedKey = Key('cross-device-fleet-execution-filter-applied')`
  - `executionFilterPendingKey = Key('cross-device-fleet-execution-filter-pending')`
- **状态与诚实边界**：
  1. **全空退化**：`summary == null && remediationPlan == null && executionReport == null` 时维持既有 `WorkbenchStateView.empty`（不展示执行报告区块）。
  2. **独立报告视图**：`summary == null && remediationPlan == null && executionReport != null` 时展示 `仅执行报告视图` 徽章，同时永久保留 `直接 RTC 不可用（托管网络策略）` 与 `仅限云端 Linux 本机验证` 诚实锁。
  3. **摘要一致性 fail-closed 告警**：
     - 当 `effectivePlan != null && executionReport.sourcePlanDigest != effectivePlan.planDigest` 时，显式展示 `计划摘要不匹配（非当前处置计划）` 警告徽章；
     - 当 `summary != null && executionReport.sourceSummaryDigest != summary.summaryDigest` 时，显式展示 `摘要不匹配（非当前车队快照）` 警告徽章。
  4. **会话重建强提示**：当 `executionReport.requiresRebuildCount > 0` 时，显式展示 `需要重建会话接收器` 错误色徽章（`EditingBayTokens.statusError`），绝不隐藏或降级为普通信息。
  5. **汇总指标**：展示 `已执行`（`appliedCount`）、`已跳过`（`skippedCount`）、`已延后`（`deferredCount`）、`仅建议`（`advisoryCount`）、`需重建`（`requiresRebuildCount`）、`自动驱逐过期: 开启/关闭`（`allowAutoEvictStale`）与 `报告摘要`（`reportDigest` 前 12 位）。
  6. **隔离节点清单（`quarantinedPeerIds`）**：严格按执行报告既有字典序渲染隔离节点标签与 `已隔离` 错误色徽章；若提供 `onReleaseQuarantine`，为每个隔离节点提供 `>= 48×48dp` 的页内 `解除隔离` 按钮（零弹窗）。
  7. **执行记录明细（`records`）**：严格保持 `executionReport.records` 原始确定性顺序（不重排）；`>= 48×48dp` 展开/收起按钮 + 筛选胶囊（`全部` / `已执行` / `待处理`［含 `deferred`、`advisoryOnly`、`requiresSessionRebuild`］）；结果文案映射：`applied`→`已执行`、`skippedAlreadyApplied`→`已跳过（重复）`、`deferred`→`已延后`、`advisoryOnly`→`仅建议`、`requiresSessionRebuild`→`需重建接收器`，并按布尔标记展示 `已从接收器驱逐` / `保留防重放水位` / `已隔离`。

### 3.2 `CrossDeviceDispatchDiagnosticsDock`（`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`）
- `CrossDeviceDiagnosticsData` 新增可选字段 `final ComputeSessionFleetRemediationExecutionReport? fleetExecutionReport;`（默认 `null`），纳入 `hasAnyArtifact`。
- 条件挂载升级为 `if (d.fleetSummary != null || d.fleetRemediationPlan != null || d.fleetExecutionReport != null)`，透传 `executionReport: d.fleetExecutionReport`。
- `supportedStripCount` 保持 **`11`** 不变。

---

## 4. 严格边界与禁止项

- 全量使用 `package:material_ui/material_ui.dart` 与 `Color(EditingBayTokens.*)`，所有交互控件 `>= 48×48dp`，零弹窗（无 `showDialog`/`AlertDialog`/`\bDialog\b`/`showModalBottomSheet`），零 `dart:io`/`dart:ffi`/`studio_sdk` barrel/`Color(0x...)`/`DateTime.now`/`Timer.`。
- 零触碰 `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`packages/studio_peer_ui/`、`packages/studio_document/`、`packages/studio_sdk/`、字幕域、音频域、schema v9、`LICENSE.core`、`docs/implementation/` 及任何关闭项。
- 仅限云端 Linux 本机 widget 测试验证口径，不宣称六端真机验收或直接 RTC 可用。

---

## 5. TDD 与验证计划（编码阶段执行）

编码须在 **UI Batch 36（`2f3744c9`）合入主线** 且 **本规划齐 4/4 ✅** 后基于最新主线开分支实施：
1. **严格先红后绿**：先新建 `packages/studio_editor_ui/test/cross_device_fleet_execution_strip_20261219_test.dart`（T1–T4）跑得 `RED_EXIT=1` 后再实现库代码：
   - **T1**：`summary == null && remediationPlan == null && executionReport == null` 维持空态；真实执行报告在 `390×844` 与 `1280×800` 下零溢出渲染汇总计数、`reportDigest` 前缀、`需要重建会话接收器` 徽章与诚实锁；
   - **T2**：确定性记录顺序保序、`>= 48×48dp` 展开与 `全部`/`已执行`/`待处理` 筛选、隔离节点列表展示与 `onReleaseQuarantine` 回调触发（触控目标 `>= 48×48dp`）；
   - **T3**：独立 `executionReport`（`summary == null && remediationPlan == null`）展示 `仅执行报告视图`；`sourcePlanDigest` 与 `sourceSummaryDigest` 不匹配时 fail-closed 显式告警；
   - **T4**：`CrossDeviceDispatchDiagnosticsDock` 仅传入 `fleetExecutionReport` 时正确挂载 `CrossDeviceFleetDiagnosticsStrip` 与执行报告区，且 `supportedStripCount == 11` 不变。
2. **静态门禁**：T4 正则门禁 `STATIC_GATE_0_HITS`。
3. **分析与回归**：`dart analyze` 0 issues；`flutter test --no-pub` 6 套件（Batch 37 + Batch 36 + Batch 35 + P0-A + `WorkbenchStateView` + `EditingBayTokens` 一致性）全绿。

---

## 6. 自审清单与 R1 修正记录

- **接口核验（已逐行对照 `3bb10d50` 源码）**：已核实 `ComputeSessionFleetRemediationExecutionReport` 全部字段（`sourcePlanDigest`、`sourceSummaryDigest`、`allowAutoEvictStale`、`appliedCount`、`skippedCount`、`deferredCount`、`advisoryCount`、`requiresRebuildCount`、`quarantinedPeerIds`、`records`、`reportDigest`、`directRtcAvailable`）及 `ComputeRemediationActionOutcome` 5 枚举值与 `ComputeFleetRemediationExecutionRecord` 布尔标记。
- **R1 自审修正**：
  1. 补充了双摘要一致性校验（同时比对 `sourcePlanDigest` 与 `sourceSummaryDigest`），避免出现“summary 匹配但 plan 过期”的漏检；
  2. 明确 `onReleaseQuarantine` 仅为只读 UI 意图回调、不在 widget 内直接调用 `executor.releaseQuarantine`，防止 UI 层隐式副作用；
  3. 明确编码前置条件为“UI Batch 36 合入主线 + 本规划齐 4/4 ✅”，避免在 `cross_device_fleet_diagnostics_strip.dart` 产生合并冲突。

## 7. R2 编码实测记录（2026-12-19，仅限云端 Linux 本机验证）
- 基于主线 `9020bcc6`（已含 UI Batch 36 与 XD10 Batch 34），在本规划齐 4/4 ✅ 后开展严格 RED → GREEN TDD：
  - 先写 `packages/studio_editor_ui/test/cross_device_fleet_execution_strip_20261219_test.dart`（T1–T4）跑得 `RED_EXIT=1`；
  - 实现 `CrossDeviceFleetDiagnosticsStrip` 执行报告区（含双摘要不匹配告警、`requiresRebuildCount > 0` 错误徽章、字典序隔离清单 + 可选 `>= 48×48dp` `onReleaseQuarantine`、保序执行记录 + 筛选与 `didUpdateWidget` 同步）及 `CrossDeviceDispatchDiagnosticsDock` 三选一挂载；
  - T4 静态门禁：**`STATIC_GATE_0_HITS`**；
  - `dart analyze`（3 个新建/修改 `.dart` 文件）：**`No issues found!`**；
  - `flutter test --no-pub` 6 套件（Batch 37 + Batch 36 + Batch 35 + P0-A + `WorkbenchStateView` + `EditingBayTokens` 一致性）：**22/22 全绿**。
- 诚实边界：仅限云端 Linux 本机 widget 测试验证，未完成六端真机验收，直接 RTC 仍不可用（托管网络策略）。
