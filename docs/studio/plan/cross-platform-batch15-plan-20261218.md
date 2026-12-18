# 跨端 Batch 15 纯文档规划：同会话跨设备分片结果汇合与失败重试协调器 `ComputeWorkloadChunkAssembler`（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、字幕导出、美术设计）互审 4/4 通过，且前置依赖 **Batch 14（`87b55434`）** 合入主线后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`cc3c75ee`**（编码前置依赖：跨端 Batch 14 `87b55434` 合入主线，与全部队友分支零文件重叠）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch15-plan-20261218` · `kuaduan/cross-platform-batch15-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_peer_ui/` 纯 Dart 子库层实现 XD10 同会话跨设备分片计算的结果汇合、完整性/微秒连续性校验与失败分片重试清单生成（零 `dart:io`/`dart:ffi`/`package:flutter/`），仅在云端 Linux 本地执行纯 Dart / Flutter 单元测试；**`directRtcAvailable` 恒为 `false`（托管网络策略下直接 RTC 候选不可用，绝不重试或绕过）；不宣称六端真机验收完成，`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`，预览与导出整体仍不一致**。

---

## 1. 背景与当前缺口（对照 `cc3c75ee` 及前置 Batch 14 `87b55434` 实码）

1. **已有能力**：
   - `ComputeSessionCoordinator` 与 `ComputePeerLeaseRebalancer`（Batch 13 `4e09b1b9`）管理节点生命周期、租约驱逐与排队回迁；
   - `ComputeWorkloadPartitionPlanner`（Batch 14 `87b55434`，审查中）将连续时间线 `[0, totalDurationUs)` 确定性切分为无间隙无重叠微秒分片并按跨设备槽位规划 `ComputeWorkloadPartitionPlan`。
2. **当前缺口**：
   - 当远端节点与本地 CPU 回退分别异步完成或失败各自负责的分片后，尚缺少一个**纯 Dart、Web-safe、fail-closed 的分片结果汇合与失败重试协调器**：
     1. 无法统一追踪每个分片的状态（`pending` / `completed` / `failed`）、产出节点、尝试次数与确定性摘要（`artifactDigest`）；
     2. 当某个远端节点执行分片失败或中途掉线时，缺少只针对失败/未完成分片生成最小重算 `ComputeJobRequirement` 清单而不丢弃已完成分片的能力；
     3. 缺少在全部 `[0, totalDurationUs)` 微秒区间 100% 连续覆盖且无摘要冲突前严格锁定 `assemblyReady == false` 的门禁与有序汇合清单输出。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_peer_ui/lib/compute_workload_chunk_assembler.dart`（不改 `studio_peer_ui.dart` barrel 与既有文件），消费 `ComputeWorkloadPartitionPlan` 并输出确定性 `ComputeWorkloadAssemblyReport`（`studio.computeWorkloadAssembly.v1`） | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui` 依赖；与 Batch 14 及全部队友分支零文件冲突；失败分片可直接产回 `ComputeJobRequirement` 复投 `ComputeSessionCoordinator.submitJobs` 或局部重路由 | **采用** |
| 方案 B | 把分片完成态直接塞进 `ComputeWorkloadPartitionPlan` | 破坏 Batch 14 不可变计划对象语义，且改动刚送审的 Batch 14 文件 | 否决 |
| 方案 C | 在 `studio_peer_io` 里边写文件边汇合 | 绑定 `dart:io`，Web 端无法复用且耦合磁盘 I/O | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件）

### 3.1 文件清单
1. **留存规划文档**：`docs/studio/plan/cross-platform-batch15-plan-20261218.md`
2. **新增纯 Dart 子库**：`packages/studio_peer_ui/lib/compute_workload_chunk_assembler.dart`（**不改** `studio_peer_ui.dart` barrel，零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`）
3. **新增 TDD 单测**：`packages/studio_peer_ui/test/compute_workload_chunk_assembler_20261218_test.dart`

### 3.2 核心类型与接口签名

```dart
enum ComputeChunkAssemblyState { pending, completed, failed }

final class ComputeChunkArtifactRecord {
  const ComputeChunkArtifactRecord({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.state,
    required this.attemptCount,
    this.producedByPeerId,
    this.executedViaLocalFallback = false,
    this.artifactDigest,
    this.failureReason,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final ComputeChunkAssemblyState state;
  final int attemptCount;
  final String? producedByPeerId;
  final bool executedViaLocalFallback;
  final String? artifactDigest;
  final String? failureReason;

  int get durationUs => endUs - startUs;
  Map<String, Object?> toJson();
}

final class ComputeWorkloadAssemblyReport {
  static const String schemaId = 'studio.computeWorkloadAssembly.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final bool directRtcAvailable; // 恒为 false
  final bool verifiedOnLinuxOnly; // 恒为 true
  final int totalDurationUs;
  final int completedDurationUs;
  final int totalChunkCount;
  final int completedChunkCount;
  final int failedChunkCount;
  final int pendingChunkCount;
  final bool assemblyReady;
  final List<String> blockingReasons;
  final List<ComputeChunkArtifactRecord> chunks;

  Map<String, Object?> toJson();
}

final class ComputeWorkloadChunkAssembler {
  ComputeWorkloadChunkAssembler.fromPlan(
    ComputeWorkloadPartitionPlan plan, {
    int maxAttemptsPerChunk = 3,
  });

  final bool directRtcAvailable; // 恒为 false
  final bool verifiedOnLinuxOnly; // 恒为 true

  /// 记录某分片成功产物（幂等同摘要不递增冲突；异摘要冲突 fail-closed 抛 StateError）。
  ComputeChunkArtifactRecord recordChunkSuccess({
    required String jobId,
    required int startUs,
    required int endUs,
    required String artifactDigest,
    String? producedByPeerId,
    bool executedViaLocalFallback = false,
  });

  /// 记录某分片失败（保留已完成分片，递增 attemptCount；超 maxAttemptsPerChunk 标记需本地兜底）。
  ComputeChunkArtifactRecord recordChunkFailure({
    required String jobId,
    required String failureReason,
    String? failedPeerId,
  });

  /// 返回仅针对未完成/失败分片的重算需求清单（已达 maxAttemptsPerChunk 的分片保留原 jobId 并供上层强制走 localFallback）。
  List<ComputeJobRequirement> collectRetryRequirements();

  /// 只读生成当前汇合报告；仅当 100% 连续无间隙完成时 assemblyReady == true。
  ComputeWorkloadAssemblyReport buildReport();
}
```

### 3.3 不变量与 Fail-Closed 边界规则
1. **Fail-Closed 校验**：
   - `maxAttemptsPerChunk <= 0` 抛 `ArgumentError`；
   - 未知 `jobId`、空白 `artifactDigest`、空白 `failureReason`、或 `startUs`/`endUs` 与原分片计划不一致一律抛 `ArgumentError`；
   - `executedViaLocalFallback == false` 且 `producedByPeerId` 为空/空白，或 `executedViaLocalFallback == true` 且 `producedByPeerId != null`，一律抛 `ArgumentError`；
   - 对已 `completed` 分片上报**不同** `artifactDigest` 抛 `StateError`（防止静默覆写造成非确定性产物）；上报**完全相同** `artifactDigest` 保持幂等不破坏状态；
   - 对已 `completed` 分片调用 `recordChunkFailure` 抛 `StateError`（不回退已完成历史）。
2. **微秒连续汇合门禁**：
   - 仅当 `completedChunkCount == totalChunkCount`、`failedChunkCount == 0`、`pendingChunkCount == 0`、且按 `chunkIndex` 排序后 `chunks.first.startUs == 0`、相邻 `prev.endUs == next.startUs`、`chunks.last.endUs == totalDurationUs`、`completedDurationUs == totalDurationUs` 时，`assemblyReady` 才为 `true`，且 `blockingReasons` 为空；
   - 其余任何情况 `assemblyReady == false`，并在 `blockingReasons` 中确定性列出具体原因（如 `INCOMPLETE_CHUNKS_PENDING`、`FAILED_CHUNKS_REQUIRING_RETRY`）。
3. **诚实口径不变量**：
   - `directRtcAvailable` 恒为 `false`，`verifiedOnLinuxOnly` 恒为 `true`；
   - `toJson()` 双次 `jsonEncode` 字节完全一致。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 全部分片乱序完成后的确定性连续汇合 | 跨远端节点与 `localFallback` 乱序上报全部分片后，`assemblyReady == true`、`completedDurationUs == totalDurationUs`、输出严格按 `chunkIndex` 有序且零缺口零重叠，重复上报同摘要保持幂等 |
| T2 | 单片失败不丢弃已完成分片，生成最小重试清单并在重试成功后转绿 | 分片失败后 `assemblyReady == false`、`blockingReasons` 含 `FAILED_CHUNKS_REQUIRING_RETRY`，`collectRetryRequirements()` 仅返回未完成/失败分片，通过本地兜底重试成功后 `assemblyReady == true` |
| T3 | Fail-Closed 负向矩阵 | 未知 `jobId`、伪造 `startUs`/`endUs`、空摘要、空失败原因、非法 `producedByPeerId`/`executedViaLocalFallback` 组合、已完结分片异摘要冲突与已完成分片回退失败均按约定抛 `ArgumentError` / `StateError` 且不污染状态 |
| T4 | 端到端衔接 Batch 14 `ComputeWorkloadPartitionPlanner` 与确定性 `toJson()` | 从 `ComputeWorkloadPartitionPlanner.plan(...)` 直接构造 `ComputeWorkloadChunkAssembler.fromPlan(plan)`，验证 `schema == 'studio.computeWorkloadAssembly.v1'`、`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`，双次 `jsonEncode` 字节完全一致 |

---

## 5. 自审清单

| 检查项 | 结论 |
| --- | --- |
| 前置依赖是否明确锁定为 Batch 14（`87b55434`）合入后基于最新主线编码？ | 是。 |
| 是否纯 Dart 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`？ | 是。 |
| 是否与 Batch 14 及全部队友分支零文件冲突（不动 barrel、不动 schema v9）？ | 是。 |
| 是否守住 `directRtcAvailable == false` 与诚实口径（不宣称六端真机验收）？ | 是。 |
| 本次提交是否零产品代码、零测试代码、未推送？ | 是，仅新增本文档。 |

---

## 6. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch15-plan-20261218.md` | 全文新增（R1） | Batch 14 完成了连续时间线的微秒分片与槽位规划，缺少分片产物确定性汇合、摘要防篡改与失败分片最小重试协调器 | 基于 `cc3c75ee` 起草纯 Dart `ComputeWorkloadChunkAssembler` 规划（`studio.computeWorkloadAssembly.v1`，3 文件、T1–T4 TDD 矩阵、前置依赖 Batch 14 `87b55434` 合入；纯文档、零产品代码、未推送） | 闭环 XD10 同会话跨设备分片计算调度链路；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `cross-platform-batch15-plan-20261218.md` | §6 R2 编码基线记录 | 规划阶段基线 `cc3c75ee`（未编码） | 四家互审 4/4 通过且 Batch 14 已合入后，基于最新主线 `8e5910fe` 按 TDD 先红后绿完成 `compute_workload_chunk_assembler.dart` 与 `compute_workload_chunk_assembler_20261218_test.dart`（T1–T4） | 按四家约定基于最新主线完成 Stage 3–4 编码与 Linux 本地复测 |
