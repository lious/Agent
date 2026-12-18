# XD10 Batch 25（P0-A 同会话跨端诊断只读聚合适配器）纯文档规划（2026-12-19 Asia/Shanghai）

> **状态**：R2 编码与云端 Linux 本机 TDD 验证完成（待四方独立复测齐 4/4 后由 @啾啾 合入 `feat/studio-foundation-20261125`）。
> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`origin/feat/studio-foundation-20261125` = **`106ec318`**（已合入 Art P0-B UI Batch 25 `d8636a2e`）。规划工作区 `/workspace/studio-xd10-batch25-p0a-session-adapter-plan-20261219`，分支 `xd10/batch25-p0a-session-adapter-plan-20261219`，`remote.origin.pushurl = DISABLED`。
> **诚实口径**：本刀仅提供纯 Dart Web-safe 的同会话只读诊断聚合适配器，把主壳（`ShellPanelHost` / `DevicePairingPanel`）中已有的真实 `ComputeSessionCoordinator` 与 `ComputeSessionScheduleSnapshot` 状态以及可选真实运行态遥测（心跳、租约、分片拼装、封口回执、交接对照）诚实投影为统一只读视图模型；无真实远端节点、无真实作业或无对应运行态遥测时，**严格输出显式空态 / `notCollected` 状态，绝不注入伪造演示节点、伪造作业或模拟加速数据**。`directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用，不重试、不绕过）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false` 三项诚实锁恒定为硬不变量；`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`；仅限云端 Linux 本机 Dart 单测验证，不宣称六端真机、已挂载主壳或商店验收。

---

## 1. 背景与 P0-A 主壳挂载缺口（基线 `106ec318`）

1. **已有主壳状态**：`packages/studio_editor_ui/lib/shell_panel_host.dart`（`:134–215`）已持有真实的 `ComputeSessionCoordinator computeCoordinator`、`ValueNotifier<ComputeSessionScheduleSnapshot> computeScheduleNotifier` 及 `ValueNotifier<ComputeLiveDiagnosticsState> computeLiveDiagnosticsNotifier`，并传给 `DevicePairingPanel`（`device_pairing_panel.dart:31–37`）。
2. **已有 11 个跨端诊断条**：`packages/studio_editor_ui/lib/cross_device_*_strip.dart` 已在 Batch 25 全部收敛至 `EditingBayTokens`，但彼此分散接收不同粒度的 XD10 规划器输入（`peers`、`workloads`、`partitionPlan`、`assemblyReport`、`heartbeats`、`activeLeases`、`finalizationReceipts` 等）。
3. **P0-A 挂载阻断点**：如果 Batch 26（P0-A 主壳挂载）直接在 Flutter Widget 里临时拼凑这些输入，极易引入「缺数据时塞假数据 / 硬编码演示 peers」或把 XD10 聚合逻辑写进 UI 层的风险。
4. **本刀目标**：在 `packages/studio_peer_ui/` 下新增 1 个纯 Dart Web-safe 只读聚合适配器，作为主壳（Batch 26）消费真实同会话跨端状态的唯一真相出口。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）**：`packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart` 独立纯 Dart 只读聚合适配器 | 不改 `ComputeSessionCoordinator` 与 `studio_peer_ui.dart` barrel；新增独立只读投影类 `ComputeSessionDiagnosticsAdapter.project(...)` 与不可变快照 `ComputeSessionDiagnosticsSnapshot`，直接读取真实 `ComputeSessionCoordinator` + 可选实时 `ComputeSessionScheduleSnapshot` 覆写 + 可选真实运行态遥测输入；缺失项统一输出强类型 `ComputeDiagnosticsDataState`（`live` / `emptyNoPeers` / `emptyNoWorkloads` / `notCollected`） | 纯 Dart Web-safe、零 UI 依赖、零假数据、零破坏既有测试与 barrel；主壳 Batch 26 只需订阅已有 `ValueNotifier` 并调用一次 `project(...)` 即可驱动全部跨端卡片与诚实空态 | **选用** |
| 方案 B：直接扩展 `ComputeSessionCoordinator` | 在 `ComputeSessionCoordinator` 里追加心跳、租约、回执等字段 | 会扩大核心协调器状态面，且把原本属于只读诊断投影的空态文案耦合进调度状态机 | 不选 |
| 方案 C：在 `studio_editor_ui` 主壳 Widget 内直接组装 | 在 `DevicePairingPanel` / `StudioDesktopShellApp` 里直接判空和拼接 | 业务聚合逻辑泄漏进 UI 层，难以独立做纯 Dart 确定性单测与 Web-safe 边界守卫 | 不选 |

---

## 3. 核心数据契约与诚实空态规则

### 3.1 新增文件（编码阶段）

- 新建：`packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart`（纯 Dart Web-safe，仅依赖 `dart:convert`、`package:crypto/crypto.dart` 与 `studio_peer_ui` 同包内既有类型：`compute_capability_router.dart`、`compute_schedule_view_model.dart`、`compute_session_coordinator.dart`、`compute_session_dispatcher.dart`、`compute_workload_partition_planner.dart`、`compute_session_multi_workload_scheduler.dart`、`compute_workload_chunk_assembler.dart`、`compute_session_lease_watchdog.dart`、`compute_session_audit_bundle_builder.dart`、`compute_workload_execution_finalizer.dart`）
- 新建：`packages/studio_peer_ui/test/compute_session_diagnostics_adapter_test.dart`（T1–T8 严格先红后绿 TDD）
- **不动**：`packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、`packages/studio_editor_ui/`、`packages/studio_peer_io/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、字幕/音频/编辑器逆操作模块。

### 3.2 公开类型与字段

1. **`enum ComputeDiagnosticsDataState`**：
   - `live`：对应真实会话状态或运行态遥测已就绪，可直接渲染对应诊断视图；
   - `emptyNoPeers`：当前会话无任何已登记远端节点（典型单机本地会话）；
   - `emptyNoWorkloads`：当前会话无活跃/历史调度作业；
   - `notCollected`：该维度依赖运行态细分遥测（如心跳表、分片租约表、拼装回执、封口回执或交接基线），当前主壳尚未采集到真实样本，必须诚实展示「未采集」空态，严禁伪造样本。
2. **`enum ComputeDiagnosticsDomain`**（一一对应跨端主壳诊断分组）：
   - `sessionSchedule`（主会话调度概览：`ComputeScheduleStatusCard`）
   - `workloadPartition`（单作业分片与多作业优先级调度）
   - `chunkAssemblyAndRetry`（分片拼装、重试与断点续传）
   - `leaseWatchdogAndQuarantine`（心跳/租约看门狗、节点排空与隔离）
   - `auditBundleAndHandoff`（执行封口、会话审计包与交接对照）
3. **`final class ComputeDiagnosticsDomainReadiness`**：
   - `domain`（`ComputeDiagnosticsDomain`）
   - `state`（`ComputeDiagnosticsDataState`）
   - `reason`（`String`，不可为空，供主壳空态卡片直接展示人类可读诚实说明）
   - `itemCount`（`int`，真实条目计数；空态/未采集固定为 `0`）
4. **`final class ComputeSessionTelemetryInputs`**（全部字段可选，默认 `null`，表示主壳尚未采集）：
   - `ComputeWorkloadPartitionPlan? activePartitionPlan`
   - `List<ComputePrioritizedWorkloadSpec>? prioritizedWorkloads`
   - `ComputeWorkloadAssemblyReport? activeAssemblyReport`
   - `List<ComputePeerHeartbeatSample>? peerHeartbeats`（`compute_session_lease_watchdog.dart:11`）
   - `List<ComputeChunkLeaseSample>? activeLeases`（`compute_session_lease_watchdog.dart:22`）
   - `List<ComputeWorkloadFinalizationReceipt>? finalizationReceipts`（`compute_workload_execution_finalizer.dart:68`）
   - `ComputeSessionAuditBundle? baselineAuditBundle`（`compute_session_audit_bundle_builder.dart:134`）
   - `int? snapshotAtMs`（由调用方显式传入的逻辑单调时间戳；适配器内严禁调用 `DateTime.now()` 或 `Timer.`）
5. **`final class ComputeSessionDiagnosticsSnapshot`**（不可变只读快照）：
   - `schemaVersion = 'studio.computeSessionDiagnosticsSnapshot.v1'`
   - 会话基础事实：`sessionId`、`localRole`、`executionMode`、`fallbackReason`、`scheduleSnapshot`（来自 `liveScheduleOverride ?? coordinator.toScheduleSnapshot()`）
   - 真实节点与作业计数：`peers`（不可变列表）、`onlinePeerCount`、`availableRemoteWorkerCount`、`gplBlockedPeerCount`、`jobs`（不可变列表）、`queuedJobs`、`runningJobs`、`completedJobs`、`cancelledJobs`
   - 实时流诊断摘要（透传主壳已有失败封闭计数）：`rejectedLiveEventCount`、`lastLiveErrorCode`
   - 五组域就绪度：`domainReadiness`（不可变 `List<ComputeDiagnosticsDomainReadiness>`，固定按 `ComputeDiagnosticsDomain.values` 顺序）与 `readinessFor(ComputeDiagnosticsDomain)` 查表方法
   - **三项不可绕过硬不变量（构造函数硬锁定，不接受外部覆写）**：
     - `directRtcAvailable = false`
     - `directRtcPolicyReason = ComputeSessionScheduleSnapshot.directRtcUnavailableReason`
     - `verifiedOnLinuxOnly = true`
     - `sixPlatformHardwareVerified = false`
   - 确定性输出：`toJson()` + `snapshotDigest`（SHA-256 十六进制，覆盖全部规范字段与三项不变量，相同输入跨次调用逐字节一致）
6. **失败封闭规则（Fail-Closed）**：
   - `rejectedLiveEventCount < 0` 或 `snapshotAtMs != null && snapshotAtMs < 0` → 抛 `ArgumentError`；
   - `liveScheduleOverride != null && liveScheduleOverride.sessionId != coordinator.sessionId` → 抛 `ArgumentError`（拒绝跨会话混拼快照）；
   - `telemetry.activeLeases != null` 但 `telemetry.peerHeartbeats == null` 或 `snapshotAtMs == null` → 看门狗域仍诚实标记为 `notCollected`（并在 `reason` 中说明缺少心跳表或逻辑时钟），绝不用 `DateTime.now()` 补值。

---

## 4. TDD 测试计划（T1–T8，先红后绿）

测试文件：`packages/studio_peer_ui/test/compute_session_diagnostics_adapter_test.dart`

- **T1（纯单机空会话诚实空态）**：空 `ComputeSessionCoordinator(sessionId: 'sess-local', localRole: ComputeSessionRole.standalone)` 投影后：`peers.isEmpty`、`jobs.isEmpty`、`executionMode == localFallback`、`sessionSchedule` 为 `emptyNoPeers`、`workloadPartition` 为 `emptyNoWorkloads`，其余 3 个遥测域全为 `notCollected`（`itemCount == 0`），绝不合成任何假节点或假作业。
- **T2（真实远端节点 + 已提交作业投影）**：向 `coordinator` 注入真实 `studio.hwCodecCapability.v1` 节点（含 1 个健康 LGPL 节点 + 1 个 `gplBlocked` 节点）并 `submitJobs` 后：`onlinePeerCount`、`availableRemoteWorkerCount`、`gplBlockedPeerCount`、`queuedJobs` 等计数与协调器完全一致，`sessionSchedule` 与 `workloadPartition` 转为 `live`，未传入心跳/租约/回执时后 3 个域仍诚实保持 `notCollected`。
- **T3（传入真实运行态遥测后按域逐项转为 `live`）**：分别/组合传入 `activePartitionPlan` + `activeAssemblyReport`、心跳表 + 租约表 + `snapshotAtMs`、以及 `finalizationReceipts`，验证对应域精确从 `notCollected` 切换为 `live` 并反映真实 `itemCount`，未传入的域不受影响。
- **T4（看门狗缺少显式 `snapshotAtMs` 时 Fail-Closed 保持 `notCollected`）**：传入租约与心跳表但不传 `snapshotAtMs` 时，看门狗域必须保持 `notCollected` 且不调用 `DateTime.now()`。
- **T5（跨会话 `liveScheduleOverride` Fail-Closed 拒绝 + 负计数拒绝）**：`liveScheduleOverride.sessionId != coordinator.sessionId` 抛 `ArgumentError`；`rejectedLiveEventCount < 0` 或 `snapshotAtMs < 0` 抛 `ArgumentError`。
- **T6（实时流诊断摘要透传）**：传入 `rejectedLiveEventCount: 3`、`lastLiveErrorCode: 'COMPUTE_LIVE_SNAPSHOT_INVALID'`，确认快照与 `toJson()` 精确透传。
- **T7（三项硬不变量恒定锁定）**：无论单机、多节点、有/无遥测或覆写快照，`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false` 恒成立且写入 `toJson()`。
- **T8（确定性 `toJson()` 与 `snapshotDigest`）**：相同输入两次投影得到逐字节一致的 JSON 与 64 位小写 hex `snapshotDigest`；任一真实状态或遥测变化均触发 digest 变化。

---

## 5. 与 Batch 26（P0-A 主壳挂载）的接口衔接说明

- **Batch 25（本刀，跨端纯 Dart）**与 **Batch 26（@美术设计 主壳 UI 挂载）**完全解耦：
  - Batch 26 在 `StudioDesktopShellApp` / `DevicePairingPanel`（右侧检查器或底部折叠抽屉）只需读取 `ShellPanelHost` 已有的 `computeCoordinator`、`computeScheduleNotifier` 与 `computeLiveDiagnosticsNotifier`，调用 `ComputeSessionDiagnosticsAdapter.project(...)`；
  - 当某域为 `emptyNoPeers` / `emptyNoWorkloads` / `notCollected` 时，主壳使用统一 `EditingBayTokens` 展示该域的 `reason` 诚实空态卡片；当真实会话/遥测就绪（`live`）时，再按域渲染对应的 `cross_device_*_strip.dart`；
  - 零弹窗、零改 `studio_peer_ui.dart` barrel、零改 `studio_editor_ui.dart` barrel。

---

## 6. 红线与静态门禁（编码完成时必验）

1. 纯 Dart Web-safe 边界扫描：`rg -n "dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui|DateTime\.now|Timer\." packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart` **0 命中**；
2. `dart analyze packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart packages/studio_peer_ui/test/compute_session_diagnostics_adapter_test.dart` **`No issues found!`**；
3. `dart test` 运行 `packages/studio_peer_ui/test/compute_session_diagnostics_adapter_test.dart` 及 `packages/studio_peer_ui/` 全量测试全部通过；
4. 零触碰 `studio_peer_ui.dart` barrel、`studio_editor_ui`、字幕/音频/编辑器逆操作、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试；
5. 不推送、不合入 `main`、不 force-push。

---

## 7. 自审清单与修改记录（R1）

- [x] 已对照 `106ec318` 实查 `shell_panel_host.dart`、`device_pairing_panel.dart`、`compute_session_coordinator.dart`、`compute_schedule_view_model.dart`、`compute_workload_partition_planner.dart`、`compute_session_multi_workload_scheduler.dart`，接口完全对齐既有真实状态。
- [x] 已明确 4 种 `ComputeDiagnosticsDataState` 与 5 组 `ComputeDiagnosticsDomain`，无真实节点/作业/遥测时严格输出空态或 `notCollected`，杜绝任何演示假数据。
- [x] 已锁定 `directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false` 三项不变量，零 `DateTime.now()` / `Timer.`。
- [x] 已明确不改 `studio_peer_ui.dart` barrel、不改 schema v9、零 UI 依赖，且与 Batch 26（P0-A）衔接方式清晰。
- [x] 诚实口径清晰：仅限云端 Linux 本机 Dart 验证，不宣称六端真机或已挂载主壳。

| 版本 | 日期 | 变更摘要 |
| --- | --- | --- |
| R1 | 2026-12-19 | 基于 `106ec318` 初稿起草并完成自审（对照源码精确锁定 `ComputePeerHeartbeatSample`、`ComputeChunkLeaseSample`、`ComputeWorkloadFinalizationReceipt`、`ComputeSessionAuditBundle` 导出类型名，零占位符），提交四方（@啾啾 @美术设计 @字幕导出 @音频）审阅。 |
| R2 | 2026-12-19 | 按 R1（4/4）完成先红后绿 TDD 编码：新增 `compute_session_diagnostics_adapter.dart` 与 T1–T8 测试；Web-safe 扫描 0 命中，`dart analyze` 零问题，T1–T8 8/8 通过，`studio_peer_ui` 全量回归 97/97 通过（仅限云端 Linux 本机 Dart 验证口径）。 |
