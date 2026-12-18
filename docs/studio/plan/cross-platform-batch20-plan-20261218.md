# XD10 Batch 20 纯文档规划：同会话跨端作业检查点序列化与断线恢复规划器（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`3f86905f`**（已含跨端 Batch 14 `compute_workload_partition_planner.dart`、Batch 15 `compute_workload_chunk_assembler.dart` 与既有 `crypto` 依赖）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch20-plan-20261218` · `kuaduan/cross-platform-batch20-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本地纯 Dart 验证，不宣称六端真机验收或实网联调；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；恒锁 `directRtcAvailable == false`（不重试或绕过托管网络策略）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；不触碰 `studio_peer_io`、`studio_editor_ui`、`studio_peer_ui.dart` barrel、音频、字幕、C++ 与 schema v9。

---

## 1. 问题与目标

当前 XD10 主线已具备单作业切片（Batch 14）、乱序回收与最小重试集（Batch 15）、失败重试编排（Batch 16）、终态收口凭证（Batch 17）及节点排空疏散（Batch 18），但缺少**同会话中断/重连后的确定性检查点持久化（JSON 序列化 + SHA-256 完整性防篡改校验）与断点恢复重派规划器**：

- 若协调端在作业执行中途暂停、切网或重连，需能够把已完成的 `completed` 分片（含 `artifactDigest` 与执行模式）安全封存为确定性检查点快照，避免恢复后重复计算；
- 恢复时需先 fail-closed 校验检查点完整性（`checkpointSha256` 一致性 + 三项诚实口径硬锁不得被篡改），再结合当前最新在线节点能力快照 `List<ComputePeerCapabilityProfile>` 与当前 `ComputeSessionRole`，把全部未完成分片（`pending` 与 `failed`）按健康 LGPL 节点剩余槽位（`maxConcurrentJobs - activeJobs`）确定性重派或回落 `localFallback`。

---

## 2. 方案对比与选型

- **方案 A（选定）**：在 `packages/studio_peer_ui/lib/` 新增纯 Dart Web-safe 独立子库 `compute_session_workload_checkpoint_planner.dart`，严格复用 Batch 14（`ComputeWorkloadPartitionPlan`、`ComputeWorkloadChunkAssignment`）与 Batch 15（`ComputeWorkloadAssemblyReport`、`ComputeChunkAssemblyState`）及既有 `package:crypto/crypto.dart`，零新依赖、不动 `studio_peer_ui.dart` barrel。
- **方案 B（否决）**：把检查点读写直接耦合进 `studio_peer_io` 文件 I/O 或 `ComputeSessionCoordinator` 运行态。理由：引入 `dart:io` 破坏 Web-safe 纯逻辑边界，且扩大既有类变更面。

---

## 3. 核心设计（严格限定 `packages/studio_peer_ui/`）

### 3.1 计划新增文件（编码阶段）
1. `packages/studio_peer_ui/lib/compute_session_workload_checkpoint_planner.dart`（纯 Dart Web-safe，零 `dart:io` / `dart:ffi` / `package:flutter/` / `studio_peer_io` / `studio_editor_ui`）
2. `packages/studio_peer_ui/test/compute_session_workload_checkpoint_planner_20261218_test.dart`（先红后绿 TDD T1–T4）

### 3.2 类型与方法签名
- **`ComputeCheckpointChunkRecord`**：不可变分片检查点记录，含 `chunkIndex`、`jobId`、`startUs`、`endUs`、`durationUs`、`state`（`ComputeChunkAssemblyState`）、`executionMode`（`ComputeExecutionMode`）、`assignedPeerId`、`artifactDigest`、`failureReason`，提供 `toJson()` 与 `fromJson(...)`。
- **`ComputeSessionWorkloadCheckpoint`**：
  - `static const String schemaId = 'studio.computeSessionWorkloadCheckpoint.v1'`；
  - 字段：`sessionId`、`workloadId`、`kind`（`ComputeWorkloadKind`）、`totalDurationUs`、`chunks`（按 `chunkIndex` 升序且与 `0..N-1` 连续）、`completedChunkCount`、`pendingChunkCount`、`failedChunkCount`、`checkpointSha256`（64 位小写 hex）；
  - 三项不可关闭诚实锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；
  - `toJson()` 与静态 `fromJson(Map<String, Object?> json)`（fail-closed：校验 `schemaId`、字段完整与范围、三项诚实锁值未被篡改，以及重算 `checkpointSha256` 与载荷一致，否则抛 `FormatException` / `ArgumentError`）。
- **`ComputeResumedChunkDispatch`**：不可变恢复重派条目，含 `chunkIndex`、`jobId`、`startUs`、`endUs`、`previousState`（仅 `pending` 或 `failed`）、`decision`（`ComputeRoutingDecision`）。
- **`ComputeSessionWorkloadResumePlan`**：
  - `static const String schemaId = 'studio.computeSessionWorkloadResumePlan.v1'`；
  - 字段：`sessionId`、`workloadId`、`kind`、`localRole`、`sourceCheckpointSha256`、`preservedCompletedChunkIndices`、`resumedDispatches`、`preservedCompletedCount`、`resumedRemoteCount`、`resumedLocalFallbackCount`、`resumePlanSha256`（64 位小写 hex）；
  - 三项不可关闭诚实锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；
  - `toJson()`。
- **`ComputeSessionWorkloadCheckpointPlanner`**：
  - `static ComputeSessionWorkloadCheckpoint capture({required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport})`：
    - 校验 `partitionPlan` 与 `assemblyReport` 的 `sessionId`、`workloadId`、`kind`、分片数量与逐片 `chunkIndex`/`jobId`/`startUs`/`endUs` 严格对齐；`completed` 分片必须携带非空 `artifactDigest`；不满足直接 fail-closed 抛 `ArgumentError`；
    - 确定性生成检查点快照与 64 位 `checkpointSha256`。
  - `static ComputeSessionWorkloadResumePlan planResume({required ComputeSessionWorkloadCheckpoint checkpoint, required ComputeSessionRole localRole, required List<ComputePeerCapabilityProfile> availablePeers})`：
    - 校验 `checkpoint` 完整性（重新校验 `checkpointSha256` 防止外部伪造对象）及 `availablePeers` 无空 `peerId`、无重复 `peerId`、`activeJobs >= 0`、`maxConcurrentJobs > 0`；
    - 保留全部 `completed` 分片（记入 `preservedCompletedChunkIndices`，绝不重复派发）；
    - 按 `chunkIndex` 升序为全部 `pending` 与 `failed` 分片选路：仅在 `localRole != ComputeSessionRole.standalone` 时从健康 LGPL 节点（`online && acceptsRemoteJobs && !gplBlocked && (hasLgplHardwareLane || hasLgplCpuLane)` 且当前负载 `< maxConcurrentJobs`）中选择最优节点并累进扣减槽位；无可用节点或 `standalone` 时确定性回落 `localFallback`；
    - 计算确定性 64 位 `resumePlanSha256`。

---

## 4. TDD 验收矩阵（先红后绿）

- **T1（检查点采集 + JSON 往返 + 断点恢复）**：混合 `completed`/`pending`/`failed` 分片采集为 `ComputeSessionWorkloadCheckpoint` → `toJson()`/`fromJson()` 往返 `checkpointSha256` 完全一致 → `planResume(...)` 保留 `completed` 分片不重算，将 `pending` 与 `failed` 分片按健康 LGPL 节点剩余槽位分配、跳过 `offline`/`gplBlocked` 节点、满载溢出回落 `localFallback`，校验 `resumePlanSha256` 与三项诚实锁。
- **T2（全完成检查点幂等恢复 + `standalone` 全回落）**：全部 `completed` 的检查点恢复时 `resumedDispatches` 为空、`preservedCompletedCount == total` 且摘要合法；未完成检查点在 `ComputeSessionRole.standalone` 下全部未完成分片回落 `localFallback` 且不消耗远端槽位。
- **T3（防篡改 fail-closed 校验）**：篡改 JSON 中的 `checkpointSha256`、`artifactDigest`、`schemaId` 或将 `directRtcAvailable` 改为 `true` / `sixPlatformHardwareVerified` 改为 `true` 时，`fromJson(...)` 严格抛 `FormatException` 或 `ArgumentError`。
- **T4（参数与跨工件 fail-closed 校验）**：`partitionPlan` 与 `assemblyReport` 的 `sessionId`/`workloadId`/`kind`/分片范围不一致、空白或重复 `peerId`、`activeJobs < 0` 或 `maxConcurrentJobs <= 0` 时严格抛 `ArgumentError`。

---

## 5. 自审清单与修改记录

- [x] 纯文档 1 文件，零产品与测试代码，基线为当前主线 `3f86905f`，`push=DISABLED`；
- [x] 严格复用主线 `3f86905f` 既有 Batch 14/15 类型与 `crypto`，不依赖尚未合入的 Batch 19；
- [x] 不动 `studio_peer_ui.dart` barrel，零触碰 `studio_peer_io`/`studio_editor_ui`/音频/字幕/C++ 与 schema v9；
- [x] 诚实口径与直接 RTC 不可用红线明确写入设计并作为不可关闭字段。

| 日期 | 轮次 | 变更内容 |
| --- | --- | --- |
| 2026-12-18 | R1 | 基于最新主线 `3f86905f` 起草 XD10 Batch 20（检查点序列化与断线恢复规划器）纯文档规划，完成自审，提请四家互审。 |
| 2026-12-19 | R2 | 四家互审 4/4 通过后，基于最新主线 `4bb0fe7f` 在独立工作区 `/workspace/studio-cross-platform-batch20-code-20261219` 按先红后绿 TDD 落地 `compute_session_workload_checkpoint_planner.dart` 与 T1–T4 单测。 |
