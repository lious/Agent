# 跨端 Batch 16 纯文档规划：XD10 同会话跨设备失败分片重试与租约避让重排器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`8a4ee61f`**（已合入跨端 Batch 14 `1866c55a`、Batch 15 `21047248`）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch16-plan-20261218` · `kuaduan/cross-platform-batch16-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_peer_ui/` 新增 1 个纯 Dart Web-safe 独立子库与 TDD 单测（零 `dart:io`、零 `dart:ffi`、零 `package:flutter/`、零 `studio_peer_io`、`studio_editor_ui` 依赖，不动 `studio_peer_ui.dart` barrel）。编码阶段仅在云端 Linux 本地完成纯 Dart 单测；**`directRtcAvailable == false` 恒成立（托管网络策略下直接 RTC 仍不可用，绝不重试或绕过），`verifiedOnLinuxOnly == true` 恒成立；绝不宣称六端真机验收或预览与导出整体一致；`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`**。

---

## 1. 背景与当前缺口（对照 `8a4ee61f` 实码）

1. **已有能力**：
   - Batch 6 (`compute_capability_router.dart`) 提供单任务能力匹配、LGPL/GPL 许可门禁与本地回退决策；
   - Batch 13 (`compute_peer_lease_rebalancer.dart`) 提供在线设备租约失联接管与负载均衡；
   - Batch 14 (`compute_workload_partition_planner.dart`) 将时间线算力任务无间隙切分为微秒分片并按空闲槽位初排；
   - Batch 15 (`compute_workload_chunk_assembler.dart`) 接收乱序分片回传、防篡改校验摘要、聚合 `ComputeWorkloadAssemblyReport`（`studio.computeWorkloadAssembly.v1`）并产出待重试需求。
2. **当前缺口**：
   - 当 `ComputeWorkloadAssemblyReport` 中出现一个或多个 `ComputeChunkAssemblyState.failed` 分片时，尚缺一个纯 Dart 确定性**失败分片重试与故障节点避让重排器**：
     1. 必须跳过所有 `completed` 与 `pending` 分片，绝不重复调度已完成或仍在执行中的分片；
     2. 当 `excludeFailedPeers == true` 时，自动避开上一次导致该分片失败的节点（`producedByPeerId` 或原分派目标节点），优先通过 `ComputeCapabilityRouter` + 槽位计数重排到其他健康且许可合规（如 LGPL）的远端节点，避免在故障设备上反复乒乓失败；
     3. 当某分片尝试次数已达上限（`attemptCount >= maxAttemptsPerChunk`）时，按策略显式记入 `permanentlyBlockedChunkIds` 或在允许时降级到 `localFallback`（仅当尚未以本地回退耗尽上限时），绝不静默丢弃或无限重试。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_peer_ui/lib/compute_chunk_retry_orchestrator.dart`（直导 `compute_capability_router.dart`、`compute_schedule_view_model.dart`、`compute_workload_partition_planner.dart`、`compute_workload_chunk_assembler.dart`），不动 `studio_peer_ui.dart` barrel，产出确定性 `ComputeChunkRetryPlan`（`studio.computeChunkRetryPlan.v1`） | 纯 Dart Web-safe、零平台 I/O 与 Flutter UI 依赖、与现有 Batch 13–15 与全体队友分支零冲突，职责单一且便于前端行内重试条直接消费 | **采用** |
| 方案 B | 直接修改 `compute_workload_chunk_assembler.dart` 把设备发现与槽位路由塞进汇聚器 | 打破 Batch 15 汇聚器“只管结果与就绪门禁、不耦合拓扑路由”的单一职责边界，扩大回归面 | 否决 |
| 方案 C | 重试时直接复用 Batch 14 `ComputeWorkloadPartitionPlanner.plan()` 整任务重切 | 会丢失已完成分片进度并触发全量重复计算，浪费算力与电量 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅新增 2 个代码/测试文件 + 留存本文档）

### 3.1 文件清单
1. **留存规划文档**：`docs/studio/plan/cross-platform-batch16-plan-20261218.md`
2. **新增纯 Dart 子库**：`packages/studio_peer_ui/lib/compute_chunk_retry_orchestrator.dart`（纯 Dart，零平台 I/O / FFI / Flutter UI，不动 `studio_peer_ui.dart` barrel）
3. **新增 TDD 单测**：`packages/studio_peer_ui/test/compute_chunk_retry_orchestrator_20261218_test.dart`

### 3.2 核心类型与契约（逐项对齐 `8a4ee61f` 实码）
- `ComputeChunkRetryPolicy`：
  - `maxAttemptsPerChunk`（默认 `3`，须 `> 0`）；
  - `excludeFailedPeers`（默认 `true`）；
  - `fallbackToLocalOnExhausted`（默认 `false`：为 `false` 时，达到 `maxAttemptsPerChunk` 的失败分片直接进入 `permanentlyBlockedChunkIds`；为 `true` 时，若该分片尚未使用 `executedViaLocalFallback == true` 失败，则额外给一次最终 `localFallback` 兜底重排，否则进入 `permanentlyBlockedChunkIds`）。
- `ComputeChunkRetryAssignment`：
  - `chunkIndex`、`jobId`、`startUs`、`endUs`、`durationUs`、`nextAttemptNumber`；
  - `previousPeerId`、`excludedPeerIds`（不可变有序列表）、`previousFailureReason`；
  - `decision`（复用 Batch 6 `ComputeRoutingDecision`：`peerOffload` 或 `localFallback`）、`isFinalLocalFallbackEscalation`；
  - `toJson()`。
- `ComputeChunkRetryPlan`（`schemaId = 'studio.computeChunkRetryPlan.v1'`）：
  - `sessionId`、`workloadId`、`kind`（`ComputeWorkloadKind`）、`localRole`（`ComputeSessionRole`）；
  - 恒锁诚实口径字段：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`；
  - 统计与明细：`skippedCompletedChunkCount`、`skippedPendingChunkCount`、`retryAssignments`（按 `chunkIndex` 升序）、`permanentlyBlockedChunkIds`（按 `chunkIndex` 升序）、`reassignedPeerCount`、`localFallbackRetryCount`；
  - 确定性 `toJson()`。
- `ComputeChunkRetryOrchestrator`：
  - `ComputeChunkRetryPlan planRetries({required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport, required ComputeSessionRole localRole, required List<ComputePeerDescriptor> availablePeers, ComputeChunkRetryPolicy policy = const ComputeChunkRetryPolicy()})`；
  - **Fail-closed 参数校验**（立即抛 `ArgumentError`）：
    1. `partitionPlan.sessionId != assemblyReport.sessionId` 或 `partitionPlan.workloadId != assemblyReport.workloadId` 或 `partitionPlan.kind != assemblyReport.kind`；
    2. `partitionPlan.chunks` 与 `assemblyReport.chunks` 长度不匹配或存在未注册 `jobId`；
    3. `policy.maxAttemptsPerChunk <= 0`；
    4. `availablePeers` 中存在重复 `peerId` 或非法负槽位。
  - **路由与槽位扣除规则**：
    1. 仅处理 `state == ComputeChunkAssemblyState.failed` 的分片；`completed` 与 `pending` 分片计入跳过统计、绝不重排；
    2. `localRole == ComputeSessionRole.standalone` 时所有可重试分片一律路由至 `ComputeExecutionMode.localFallback`；
    3. 非 `standalone` 时，过滤掉 `excludedPeerIds` 后，基于剩余并发槽位调用 `ComputeCapabilityRouter` 选出目标节点；命中远端卸载则扣减该节点剩余可用槽位 1，否则回退 `localFallback`。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 失败分片避开故障节点重排并保留已完成/进行中分片 | 3 片任务中分片 0 `completed`、分片 1 在 `peer-a` 上 `failed`（`attemptCount = 1`）、分片 2 `pending`；启用 `excludeFailedPeers: true` 后仅重排分片 1 且避开 `peer-a` 与不合规 GPL 节点改派给健康 LGPL 节点 `peer-b`，`skippedCompletedChunkCount == 1`、`skippedPendingChunkCount == 1`、`reassignedPeerCount == 1`；双次 `jsonEncode(plan.toJson())` 字节一致 |
| T2 | `standalone` 模式与槽位耗尽 / 无替代节点时确定性回退 `localFallback` | 当 `localRole == ComputeSessionRole.standalone`，或排除故障节点后无剩余合规可用槽位时，可重试分片确定性回退至 `ComputeExecutionMode.localFallback`，`localFallbackRetryCount` 精确匹配 |
| T3 | 重试次数耗尽门禁与 `fallbackToLocalOnExhausted` 兜底策略 | 当失败分片 `attemptCount >= maxAttemptsPerChunk` 且 `fallbackToLocalOnExhausted == false` 时，直接进入 `permanentlyBlockedChunkIds` 且不产出重排项；开启 `fallbackToLocalOnExhausted == true` 时，远端耗尽分片获得 1 次 `isFinalLocalFallbackEscalation == true` 的 `localFallback` 兜底，而本地已失败耗尽的分片仍被阻断 |
| T4 | Fail-closed 参数校验矩阵与固定诚实口径 | 跨任务 `sessionId`/`workloadId`/`kind` 不匹配、分片集合不一致、`maxAttemptsPerChunk <= 0`、重复 `peerId` 均抛 `ArgumentError`；`directRtcAvailable == false` 与 `verifiedOnLinuxOnly == true` 恒成立 |

---

## 5. 自审清单
- [x] 纯文档提交，零产品代码、零测试代码；
- [x] 仅限 `packages/studio_peer_ui/` 纯 Dart 独立子库，不动 `studio_peer_ui.dart` barrel，零平台 I/O / FFI / Flutter UI / `studio_peer_io` / `studio_editor_ui` 依赖；
- [x] 所有引用类型与字段均已对照 `8a4ee61f` 实码逐一核对，无占位符或未定义接口；
- [x] `directRtcAvailable == false`、`verifiedOnLinuxOnly == true` 恒成立，绝不重试或绕过直接 RTC，不宣称六端真机验收或预览与导出整体一致；
- [x] 零触碰字幕导出、音频、UI、C++、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core` 与冻结测试；
- [x] 独立工作区、独立分支、`push=DISABLED`，未推送、未合入 `main`。

---

## 6. 修改记录
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-18） | `docs/studio/plan/cross-platform-batch16-plan-20261218.md` 全文 | 无 | 初版完成：定义 XD10 失败分片重试与故障节点避让重排器（`studio.computeChunkRetryPlan.v1`）契约、方案对比、TDD 矩阵与自审清单（基线 `8a4ee61f`） | 初稿送四位队友首轮审核 |
| R2（2026-12-18） | `docs/studio/plan/cross-platform-batch16-plan-20261218.md` §3.2 / §6 | §3.2 笔误写为 `List<ComputePeerDescriptor>` | 编码阶段基于 `8a4ee61f` 按先红后绿 TDD 实现，严格对齐 `compute_capability_router.dart` 实码类型 `List<ComputePeerCapabilityProfile>` | 采纳 @美术设计 编码对齐提示，4/4 通过后转入 Stage 3 TDD 编码 |
