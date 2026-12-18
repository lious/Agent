# Studio 跨端 XD10 Batch 17 纯文档规划：同会话跨端算力分片收口核验与确定性交付清单门禁（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、美术设计）互审 4/4 通过后，再基于届时最新主线另开编码工作区按 TDD 先红后绿实现。
> **基线**：`origin/feat/studio-foundation-20261125` = **`af4886cb`**（已合入跨端 Batch 14 分片规划 `ComputeWorkloadPartitionPlanner`、Batch 15 分片回拢 `ComputeWorkloadChunkAssembler` 与 Batch 16 失败分片重试编排 `ComputeChunkRetryOrchestrator`）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch17-plan-20261218` · `kuaduan/cross-platform-batch17-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_peer_ui/` 新增 1 个纯 Dart Web-safe 子库与 1 份纯 Dart TDD 单测，**不改 `studio_peer_ui.dart` barrel，不触碰 `studio_peer_io`、`studio_editor_ui`、字幕导出、音频、C++ 或 schema v9**。
> **诚实口径**：本批仅在云端 Linux 本地通过纯 Dart 静态检查与单测验证，**绝不宣称六端真机验收或实网联调完成；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；恒锁 `directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用，绝不重试或绕过）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；预览与导出仍整体不一致**。

---

## 1. 背景、目标与选型对比

Batch 14–16 已打通 XD10 同会话跨端算力调度的「切分 → 回拢 → 失败重试」三段闭环，但在进入真正交付/落盘前仍缺少统一的**只读收口核验与确定性交付清单门禁（Execution Finalizer）**：需要把 `ComputeWorkloadPartitionPlan`（Batch 14）、`ComputeWorkloadAssemblyReport`（Batch 15）与可选的 `ComputeChunkRetryPlan`（Batch 16）交叉校验为一份不可变、确定性 SHA-256 封印的交付回执，供上层渲染/导出管线与工作台审计条消费。

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_peer_ui/lib/` 新增纯 Dart Web-safe 子库 `compute_workload_execution_finalizer.dart`（仅依赖 `dart:convert`、`package:crypto/crypto.dart` 与同包 Batch 14–16 纯 Dart 子库），输出不可变 `ComputeWorkloadFinalizationReceipt`（`studio.computeWorkloadFinalizationReceipt.v1`）与确定性 `manifestSha256` | 零平台 I/O、零 FFI、零 Flutter UI 依赖、全端 Web-safe，直接复用包内已有 `crypto: ^3.0.8`，不改既有公开 API 与 barrel，与全体队友分支零冲突 | **采用** |
| 方案 B | 在 `ComputeWorkloadChunkAssembler` 内混入重试计划交叉核验与交付清单封印 | 违反单一职责、增大 Batch 15 已稳定文件冲突面，且难以独立审计收口门禁 | 否决 |
| 方案 C | 依赖本地文件系统扫描分片产物字节再算哈希 | 引入平台 I/O 依赖，破坏 Web/多端纯 Dart 边界，且云端 Linux 无法代表六端真机落盘 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `af4886cb`）

### 2.1 输入契约（严格对齐 `af4886cb` 既有类型）
- `ComputeWorkloadPartitionPlan partitionPlan`（`compute_workload_partition_planner.dart`）：读取 `sessionId`、`workloadId`、`kind`、`localRole`、`totalDurationUs`、`coveredDurationUs`、`chunks`（`chunkIndex`、`jobId`、`startUs`、`endUs`）。
- `ComputeWorkloadAssemblyReport assemblyReport`（`compute_workload_chunk_assembler.dart`）：读取 `sessionId`、`workloadId`、`kind`、`totalDurationUs`、`completedDurationUs`、`totalChunkCount`、`completedChunkCount`、`failedChunkCount`、`pendingChunkCount`、`assemblyReady`、`blockingReasons`、`chunks`（`ComputeChunkArtifactRecord`：`chunkIndex`、`jobId`、`startUs`、`endUs`、`durationUs`、`state`、`attemptCount`、`producedByPeerId`、`executedViaLocalFallback`、`artifactDigest`、`failureReason`）。
- `ComputeChunkRetryPlan? retryPlan`（可选，`compute_chunk_retry_orchestrator.dart`）：读取 `sessionId`、`workloadId`、`kind`、`localRole`、`retryAssignments`、`permanentlyBlockedChunkIds`、`reassignedPeerCount`、`localFallbackRetryCount`。

### 2.2 核心公开类型与方法（`packages/studio_peer_ui/lib/compute_workload_execution_finalizer.dart`）
1. `enum ComputeWorkloadFinalizationStatus { readyToCommit, awaitingPending, retryablePartial, blockedRequiresIntervention }`
2. `final class ComputeWorkloadFinalizationEntry`：每个已完成分片的有序交付条目，含 `chunkIndex`、`jobId`、`startUs`、`endUs`、`durationUs`、`artifactDigest`、`producedByPeerId`、`executedViaLocalFallback`、`attemptCount` 与 `toJson()`。
3. `final class ComputeWorkloadFinalizationReceipt`（`schemaId = 'studio.computeWorkloadFinalizationReceipt.v1'`）：
   - 标识与状态：`sessionId`、`workloadId`、`kind`、`localRole`、`status`、`canCommitOutput`（恒等于 `status == ComputeWorkloadFinalizationStatus.readyToCommit`）；
   - 统计与贡献：`totalDurationUs`、`completedDurationUs`、`totalChunkCount`、`completedChunkCount`、`failedChunkCount`、`pendingChunkCount`、`remoteCompletedChunkCount`、`localFallbackCompletedChunkCount`、`peerContributionCounts`（按 `peerId` 字典序排列的不可变 `Map<String, int>`）；
   - 有序交付清单与封印：`orderedEntries`（仅当全部完成时按 `chunkIndex` `0..N-1` 连续排列；否则为空列表）、`manifestSha256`（当 `canCommitOutput == true` 时对规范化有序载荷计算确定性 64 位小写十六进制 SHA-256；否则为 `null`，防止对未就绪结果产生伪封印）；
   - 门禁与重试摘要：`blockingReasons`（不可变列表，去重且顺序稳定）、`scheduledRetryChunkCount`、`permanentlyBlockedChunkIds`；
   - 不可覆盖诚实口径硬锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；
   - `Map<String, Object?> toJson()` 输出完整确定性 JSON。
4. `abstract final class ComputeWorkloadExecutionFinalizer`：
   - 静态方法 `static ComputeWorkloadFinalizationReceipt finalize({ required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport, ComputeChunkRetryPlan? retryPlan })`。

### 2.3 状态判定与 Fail-Closed 校验规则
- **交叉一致性 Fail-Closed（抛出 `ArgumentError`）**：
  1. `partitionPlan.sessionId` / `workloadId` / `kind` / `totalDurationUs` 与 `assemblyReport` 不一致；
  2. `partitionPlan.chunks.length != assemblyReport.totalChunkCount` 或 `assemblyReport.chunks.length != assemblyReport.totalChunkCount`；
  3. 任一 `i` 位置的 `partitionPlan.chunks[i]` 与 `assemblyReport.chunks[i]` 在 `chunkIndex`、`jobId`、`startUs` 或 `endUs` 上不一致；
  4. 当传入 `retryPlan != null` 时，其 `sessionId`、`workloadId`、`kind` 或 `localRole` 与 `partitionPlan` 不一致；
  5. 任一 `state == ComputeChunkAssemblyState.completed` 分片的 `artifactDigest` 为空或空白，或 `attemptCount <= 0`；
  6. `assemblyReport.assemblyReady == true` 但存在非 `completed` 分片或 `completedDurationUs != totalDurationUs`（状态矛盾 fail-closed 拦截）。
- **收口状态优先级**：
  1. `readyToCommit`：`assemblyReport.assemblyReady == true` 且 `failedChunkCount == 0` 且 `pendingChunkCount == 0` 且所有分片连续覆盖 `[0, totalDurationUs)` 且 `permanentlyBlockedChunkIds` 为空；此时 `canCommitOutput == true` 并生成确定性 `manifestSha256`。
  2. `blockedRequiresIntervention`：`retryPlan != null && retryPlan.permanentlyBlockedChunkIds.isNotEmpty`，或 `failedChunkCount > 0` 且未提供有效重试编排（`retryPlan == null` 或 `retryPlan.retryAssignments.isEmpty`）。
  3. `retryablePartial`：`failedChunkCount > 0` 且 `retryPlan != null && retryPlan.retryAssignments.isNotEmpty && retryPlan.permanentlyBlockedChunkIds.isEmpty`。
  4. `awaitingPending`：`failedChunkCount == 0` 且 `pendingChunkCount > 0`。

---

## 3. 计划改动文件与 TDD 验收矩阵（编码阶段执行）

- 新增产品文件：`packages/studio_peer_ui/lib/compute_workload_execution_finalizer.dart`（纯 Dart Web-safe，零平台 I/O/FFI/Flutter 依赖）。
- 新增单测文件：`packages/studio_peer_ui/test/compute_workload_execution_finalizer_20261218_test.dart`（先红后绿 TDD，覆盖 T1–T4）：
  - **T1（全片完成与确定性 SHA-256 封印）**：多节点 + `localFallback` 混合完成全部分片后，`status == readyToCommit`、`canCommitOutput == true`、`orderedEntries` 严格按 `chunkIndex` 升序、统计 `remoteCompletedChunkCount`/`localFallbackCompletedChunkCount`/`peerContributionCounts` 精确、重复执行产出完全一致的 64 位小写十六进制 `manifestSha256`，且诚实口径硬锁 `directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`。
  - **T2（未完成分片与可重试部分状态）**：仅含 `pending` 分片时返回 `awaitingPending`（`canCommitOutput == false`、`manifestSha256 == null`）；含 `failed` 分片且附带有效 Batch 16 `retryPlan` 时返回 `retryablePartial` 并暴露 `scheduledRetryChunkCount` 与 `blockingReasons`。
  - **T3（永久阻断与无重试兜底拦截）**：`retryPlan.permanentlyBlockedChunkIds` 非空，或存在 `failed` 分片却未传 `retryPlan` 时返回 `blockedRequiresIntervention`（`canCommitOutput == false`、`manifestSha256 == null`），阻断理由显式列出。
  - **T4（跨产物不一致 Fail-Closed 校验矩阵）**：会话/作业/类型/分片区间不匹配、已完成分片缺失 `artifactDigest`、`assemblyReady` 与计数矛盾、`retryPlan` 会话/角色不匹配均抛出 `ArgumentError`。
- **云端 Linux 实测命令（编码阶段必跑）**：
  - `rg -n "dart:io|dart:ffi|package:flutter/|package:studio_peer_io/|package:studio_editor_ui/" packages/studio_peer_ui/lib/compute_workload_execution_finalizer.dart`（0 命中）；
  - `dart analyze` 新增 2 个文件（`No issues found!`）；
  - `packages/studio_peer_ui` 下 `flutter test --no-pub` 联跑 Batch 17 + Batch 16 + Batch 15 + Batch 14 回归全绿。

---

## 4. 自审清单与修改记录

- [x] 所有引用类型与字段（`ComputeWorkloadPartitionPlan`、`ComputeWorkloadAssemblyReport`、`ComputeChunkArtifactRecord`、`ComputeChunkRetryPlan`）均已对照主线 `af4886cb` 实码逐一核实；
- [x] 严格限定 `packages/studio_peer_ui/` 2 个新文件，不改 `studio_peer_ui.dart` barrel，零触碰其他子系统、C++ 与 schema v9；
- [x] 零平台 I/O/FFI/Flutter 依赖，复用既有纯 Dart `package:crypto/crypto.dart`；
- [x] 诚实口径与禁用项硬锁（`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）；
- [x] 本提交仅含 1 份纯规划文档，零产品代码、零测试代码、未推送。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch17-plan-20261218.md` | 全文新增（R1） | `af4886cb` 已具备 Batch 14–16 切分/回拢/失败重试编排，缺少跨产物收口核验与确定性交付清单封印门禁 | 起草纯文档规划（定义 `ComputeWorkloadExecutionFinalizer`、`ComputeWorkloadFinalizationReceipt`、状态机、fail-closed 矩阵与 T1–T4 TDD 用例，纯文档、零代码、未推送） | 推进 XD10 同会话跨端算力调度收口闭环；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `cross-platform-batch17-plan-20261218.md` | R2 编码记录 | 规划已获四家 4/4 全票通过（`8abf887a`） | 基于最新主线 `8bbabfd2` 按先红后绿 TDD 完成 `compute_workload_execution_finalizer.dart` 与 T1–T4 单测，零改 barrel，仅云端 Linux 纯 Dart 验证 | Stage 2/3 编码与验证留痕 |
