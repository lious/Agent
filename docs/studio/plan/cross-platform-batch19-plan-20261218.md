# Studio 跨端 XD10 Batch 19 纯文档规划：同会话多作业优先级与全局槽位配额编排器（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、美术设计）互审 4/4 通过后，再基于届时最新主线另开编码工作区按 TDD 先红后绿实现。
> **基线**：`origin/feat/studio-foundation-20261125` = **`90e79d56`**（已合入跨端 Batch 14 `ComputeWorkloadPartitionPlanner`、Batch 15 `ComputeWorkloadChunkAssembler`、Batch 16 `ComputeChunkRetryOrchestrator`、Batch 17 `ComputeWorkloadExecutionFinalizer` 与 Batch 18 `ComputeSessionPeerDrainPlanner`，零未合入前置依赖）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch19-plan-20261218` · `kuaduan/cross-platform-batch19-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_peer_ui/` 新增 1 个纯 Dart Web-safe 独立子库与 1 份纯 Dart TDD 单测，**不改 `studio_peer_ui.dart` barrel，零新依赖（复用既有 `package:crypto/crypto.dart`），零触碰 `studio_peer_io`、`studio_editor_ui`、字幕导出、音频、C++ 与 schema v9**。
> **诚实口径**：本批仅在云端 Linux 本地通过纯 Dart 静态检查与单测验证，**绝不宣称六端真机验收或实网联调完成；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；恒锁 `directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用，绝不重试或绕过）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；预览与导出仍整体不一致**。

---

## 1. 背景、缺口与方案对比（对照 `90e79d56` 实码）

在 `90e79d56` 主线上，Batch 14 `ComputeWorkloadPartitionPlanner.plan(...)` 一次仅规划单个作业（`ComputeWorkloadPartitionRequest`），且默认假设传入的 `peers` 槽位仅反映当前静态快照。但在真实同会话多设备协同剪辑场景下（Web + 桌面 + 移动端），用户常在同一会话内并发触发多项算力作业（例如交互期高优先级的 `audioWaveform`、导出预览段 `renderSegment` 与后台低优先级的 `proxyTranscode`）。若各自独立调用 Batch 14，多作业会重复抢占同一台高速远端节点的槽位，导致超卖（oversubscription）或低优先级作业挤占交互作业。

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_peer_ui/lib/` 新增纯 Dart Web-safe 独立子库 `compute_session_multi_workload_scheduler.dart`，按 `(priority, submissionOrder, workloadId)` 确定性排序后依次调用 Batch 14 `ComputeWorkloadPartitionPlanner.plan(...)`，并跨作业累进扣减各健康节点已占 `activeJobs` 槽位，输出不可变 `ComputeSessionMultiWorkloadSchedule`（`studio.computeSessionMultiWorkloadSchedule.v1` + 64 位 `scheduleSha256`） | 直接复用 Batch 14 切分与路由契约、零新依赖、不动 `studio_peer_ui.dart` barrel、严格防超卖、与全体队友分支零冲突 | **采用** |
| 方案 B | 修改 Batch 14 `ComputeWorkloadPartitionPlanner.plan(...)` 签名改为接收作业列表 | 破坏已合入的 Batch 14–18 及 UI 层既有调用签名 | 否决 |
| 方案 C | 仅按提交顺序 FIFO 切分而不区分优先级 | 后台代理转码会先占满远端槽位，阻塞前台波形或关键预览段 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `90e79d56`）

### 2.1 输入契约（严格对齐 `90e79d56` 既有类型）
- `String sessionId`（非空）。
- `ComputeSessionRole localRole`（`compute_schedule_view_model.dart`；为 `ComputeSessionRole.standalone` 时全部作业确定性回落 `localFallback`）。
- `List<ComputePeerCapabilityProfile> peers`（`compute_capability_router.dart`：读取 `peerId`、`online`、`acceptsRemoteJobs`、`hasLgplHardwareLane`、`hasLgplCpuLane`、`gplBlocked`、`activeJobs`、`maxConcurrentJobs`、`realDeviceVerified`）。
- `List<ComputePrioritizedWorkloadSpec> workloads`：每项包含 `ComputeWorkloadPriority priority`（`critical` / `high` / `normal` / `background`）、`int submissionOrder`（`>= 0`）与既有 `ComputeWorkloadPartitionRequest request`（`compute_workload_partition_planner.dart`）。

### 2.2 核心公开类型与方法（`packages/studio_peer_ui/lib/compute_session_multi_workload_scheduler.dart`）
1. `enum ComputeWorkloadPriority { critical, high, normal, background }`
2. `final class ComputePrioritizedWorkloadSpec`：`priority`、`submissionOrder`、`request`（`ComputeWorkloadPartitionRequest`）与 `toJson()`。
3. `final class ComputeScheduledWorkloadEntry`：单个已编排作业结果，含 `dispatchRank`（从 0 递增）、`priority`、`submissionOrder`、`partitionPlan`（`ComputeWorkloadPartitionPlan`）、`remoteChunkCount`、`localFallbackChunkCount` 与 `toJson()`。
4. `final class ComputeSessionMultiWorkloadSchedule`（`schemaId = 'studio.computeSessionMultiWorkloadSchedule.v1'`）：
   - `sessionId`、`localRole`；
   - `scheduledWorkloads`（按确定性调度序排列的不可变 `List<ComputeScheduledWorkloadEntry>`）；
   - `peerSlotUsageByPeerId`（按 `peerId` 字典序排列的不可变 `Map<String, int>`，记录跨作业累加后的各节点最终 `activeJobs`，保证任意节点恒不超卖）；
   - `totalWorkloadCount`、`totalChunkCount`、`totalRemoteChunkCount`、`totalLocalFallbackChunkCount`；
   - 64 位小写十六进制 `scheduleSha256`（复用既有 `package:crypto/crypto.dart`）；
   - 不可覆盖诚实口径硬锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；
   - `Map<String, Object?> toJson()` 输出完整确定性 JSON。
5. `abstract final class ComputeSessionMultiWorkloadScheduler`：
   - `static ComputeSessionMultiWorkloadSchedule schedule({ required String sessionId, required ComputeSessionRole localRole, required List<ComputePeerCapabilityProfile> peers, required List<ComputePrioritizedWorkloadSpec> workloads })`。

### 2.3 全局槽位累进核算与 Fail-Closed 校验规则
- **确定性排序**：先按 `priority.index` 升序（`critical` < `high` < `normal` < `background`），同优先级按 `submissionOrder` 升序，再按 `request.workloadId` 字典序。
- **跨作业槽位累进**：每个作业调用 `ComputeWorkloadPartitionPlanner.plan(...)` 后，将其产出中所有 `executionMode == ComputeExecutionMode.peerOffload` 且 `selectedPeerId != null` 的分片数累加进该节点 `activeJobs`，再传入下一个作业，确保 `activeJobs <= maxConcurrentJobs` 绝不超卖；剩余分片自动溢出到其他健康节点或 `localFallback`。
- **Fail-Closed 校验（抛出 `ArgumentError`）**：
  1. `sessionId` 空白或 `workloads` 为空；
  2. `workloads` 含重复 `request.workloadId` 或 `submissionOrder < 0`；
  3. `peers` 含空白/重复 `peerId`，或 `activeJobs < 0` / `maxConcurrentJobs <= 0`。

---

## 3. 计划改动文件与 TDD 验收矩阵（编码阶段先红后绿）

- 新增产品文件：`packages/studio_peer_ui/lib/compute_session_multi_workload_scheduler.dart`（纯 Dart Web-safe，零平台 I/O/FFI/Flutter 依赖，不动 barrel）。
- 新增单测文件：`packages/studio_peer_ui/test/compute_session_multi_workload_scheduler_20261218_test.dart`（T1–T4）：
  - **T1（多作业优先级抢占 + 跨作业槽位不超卖 + 确定性 SHA-256）**：乱序传入 `background` / `critical` / `high` 三个作业，验证严格按优先级排序调度、高优作业优先获得健康节点槽位、低优作业在槽位满载后溢出至 `localFallback` 且 `peerSlotUsageByPeerId` 不超过 `maxConcurrentJobs`，重复调度产出一致的 64 位 `scheduleSha256` 与三项诚实口径硬锁。
  - **T2（同优先级 `submissionOrder` 与 `workloadId` 次序稳定 + 跳过 `gplBlocked`/离线节点）**：同优先级按 `submissionOrder` 与 `workloadId` 稳定排序；离线与 `gplBlocked` 节点槽位保持不变（零新增远端分配）。
  - **T3（`standalone` 全回落 `localFallback` 与单作业退化一致性）**：`localRole == ComputeSessionRole.standalone` 时所有作业全部 `localFallback`（`totalRemoteChunkCount == 0`），各节点 `peerSlotUsageByPeerId` 保持初始 `activeJobs`。
  - **T4（Fail-Closed 参数校验矩阵）**：空白 `sessionId`、空 `workloads`、重复 `workloadId`、负 `submissionOrder`、重复/空白 `peerId` 及非法槽位边界均抛出 `ArgumentError`。
- **云端 Linux 实测命令（编码阶段必跑）**：
  - `rg -n "dart:io|dart:ffi|package:flutter/|package:studio_peer_io/|package:studio_editor_ui/" packages/studio_peer_ui/lib/compute_session_multi_workload_scheduler.dart`（0 命中）；
  - `dart analyze` 新增 2 个文件（`No issues found!`）；
  - `packages/studio_peer_ui` 下 `flutter test --no-pub` 联跑 Batch 19 + Batch 18 + Batch 17 + Batch 16 + Batch 15 + Batch 14 回归全绿。

---

## 4. 自审清单与修改记录

- [x] 所有引用类型与字段（`ComputeWorkloadPartitionPlanner`、`ComputeWorkloadPartitionRequest`、`ComputeWorkloadPartitionPlan`、`ComputePeerCapabilityProfile`、`ComputeSessionRole`、`ComputeExecutionMode`）均已对照主线 `90e79d56` 实码逐一核实；
- [x] 严格限定 `packages/studio_peer_ui/` 2 个新文件，不动 `studio_peer_ui.dart` barrel，零新依赖，零触碰其他子系统、C++ 与 schema v9；
- [x] 与 Batch 14–18 完全正交，补齐多作业并发全局配额防超卖闭环；
- [x] 诚实口径硬锁（`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）；
- [x] 本提交仅含 1 份纯规划文档，零产品代码、零测试代码、未推送。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch19-plan-20261218.md` | 全文新增（R1） | `90e79d56` 已有单作业切分/回拢/失败重试/封印/节点排空（Batch 14–18），但并发多作业独立调用 Batch 14 缺少优先级排序与跨作业全局槽位防超卖编排 | 基于 `90e79d56` 起草纯文档规划（`ComputeSessionMultiWorkloadScheduler`、`ComputeSessionMultiWorkloadSchedule`、优先级与全局槽位累进、fail-closed 矩阵与 T1–T4 TDD 用例，纯文档、零代码、未推送） | 补齐 XD10 同会话多作业优先级与全局槽位配额编排；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `cross-platform-batch19-plan-20261218.md` | 编码落地（R2） | 纯文档规划 `ca3eefb1`（基线 `90e79d56`） | 4/4 过审后基于最新主线 `90e79d56` 按先红后绿 TDD 完成 `compute_session_multi_workload_scheduler.dart` 与 `compute_session_multi_workload_scheduler_20261218_test.dart`（T1–T4）并完成云端 Linux 实测验证 | 严格落实四步流程 Stage 2/3/4 并记录编码落地 |
