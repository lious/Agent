# 跨端 Batch 14 纯文档规划：同会话跨设备时间线计算分片与槽位均衡计划器 `ComputeWorkloadPartitionPlanner`（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、字幕导出、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `ae72acae`（已含跨端 Batch 12 `c86dc124`；与我方待审 Batch 13 `dc8056c0` 零文件重叠）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch14-plan-20261218` · `kuaduan/cross-platform-batch14-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_peer_ui/` 纯 Dart 子库层实现 XD10 同会话跨设备时间线计算负载的确定性分片与槽位路由计划（零 `dart:io`/`dart:ffi`/`package:flutter/`），仅在云端 Linux 本地执行纯 Dart / Flutter 单元测试；**`directRtcAvailable` 恒为 `false`（托管网络策略下直接 RTC 候选不可用，绝不重试或绕过）；不宣称六端真机验收完成，`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`，预览与导出整体仍不一致**。

---

## 1. 背景与当前缺口（对照 `ae72acae` 实码）

1. **已有能力**：
   - `compute_capability_router.dart`（`ComputeCapabilityRouter.routeJob`）与 `compute_session_dispatcher.dart`（`ComputeSessionDispatcher.dispatchBatch`）可对**已经切分好**的 `ComputeJobRequirement` 列表进行单任务/批量路由；
   - `compute_session_coordinator.dart` 管理会话节点与任务状态机；
   - `compute_live_session_health_tracker.dart`（Batch 12，已合入 `c86dc124`）追踪实时健康与迁移记录；
   - `compute_peer_lease_rebalancer.dart`（Batch 13 `dc8056c0`，待审中）负责节点租约 TTL 驱逐与排队回迁计划。
2. **当前缺口**：
   - 当 Web / iOS / Android 等轻量端在同一会话中发起长时长计算任务（如代理转码、波形提取、长片分段渲染）时，尚缺少一个**纯 Dart、无间隙、无重叠、确定性的时间线分片与跨设备槽位计划器**，把 `[0, totalDurationUs)` 自动切分为若干微秒级片段并生成可直接提交给 `ComputeSessionCoordinator.submitJobs(...)` 的 `ComputeJobRequirement` 与路由预览；
   - 若尾片过短（`< minChunkDurationUs`），需要确定性合并进前一片以避免碎片化调度，并严格保证微秒全覆盖不变量（`chunks.first.startUs == 0`、`chunks.last.endUs == totalDurationUs`、相邻 `prev.endUs == next.startUs`、零重叠零缺口）。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_peer_ui/lib/compute_workload_partition_planner.dart`，组合复用 `ComputeSessionDispatcher.dispatchBatch` 与 `ComputeCapabilityRouter`，不改 `studio_peer_ui.dart` barrel 与既有文件 | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui` 依赖；与 Batch 13 (`compute_peer_lease_rebalancer.dart`) 及全部队友分支零文件冲突；输出可直接喂给 `ComputeSessionCoordinator.submitJobs` | **采用** |
| 方案 B | 在 `ComputeSessionDispatcher` 内直接增加时间线分片方法 | 混杂通用任务分派与时间线区间切分职责，且修改既有核心文件增加冲突面 | 否决 |
| 方案 C | 在 `studio_peer_io` 内做分片 | 绑定 `dart:io`，Web 端无法直接复用 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件）

### 3.1 文件清单
1. **留存规划文档**：`docs/studio/plan/cross-platform-batch14-plan-20261218.md`
2. **新增纯 Dart 子库**：`packages/studio_peer_ui/lib/compute_workload_partition_planner.dart`（**不改** `studio_peer_ui.dart` barrel，零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`）
3. **新增 TDD 单测**：`packages/studio_peer_ui/test/compute_workload_partition_planner_20261218_test.dart`

### 3.2 核心类型与接口签名

```dart
enum ComputeWorkloadKind { proxyTranscode, renderSegment, audioWaveform }

final class ComputeWorkloadPartitionRequest {
  const ComputeWorkloadPartitionRequest({
    required this.workloadId,
    required this.kind,
    required this.totalDurationUs,
    required this.targetChunkDurationUs,
    this.minChunkDurationUs = 1000000,
    this.maxChunks = 64,
    this.preferHardwareLane = true,
    this.allowCpuFallback = true,
  });

  final String workloadId;
  final ComputeWorkloadKind kind;
  final int totalDurationUs;
  final int targetChunkDurationUs;
  final int minChunkDurationUs;
  final int maxChunks;
  final bool preferHardwareLane;
  final bool allowCpuFallback;
}

final class ComputeWorkloadChunkAssignment {
  const ComputeWorkloadChunkAssignment({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.requirement,
    required this.decision,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final ComputeJobRequirement requirement;
  final ComputeRoutingDecision decision;

  int get durationUs => endUs - startUs;
  Map<String, Object?> toJson();
}

final class ComputeWorkloadPartitionPlan {
  static const String schemaId = 'studio.computeWorkloadPartition.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final ComputeSessionRole localRole;
  final bool directRtcAvailable; // 恒为 false
  final bool verifiedOnLinuxOnly; // 恒为 true
  final int totalDurationUs;
  final int coveredDurationUs;
  final int peerOffloadChunkCount;
  final int localFallbackChunkCount;
  final List<ComputeWorkloadChunkAssignment> chunks;

  List<ComputeJobRequirement> toJobRequirements();
  Map<String, Object?> toJson();
}

abstract final class ComputeWorkloadPartitionPlanner {
  static ComputeWorkloadPartitionPlan plan({
    required String sessionId,
    required ComputeSessionRole localRole,
    required ComputeWorkloadPartitionRequest request,
    required List<ComputePeerCapabilityProfile> peers,
  });
}
```

### 3.3 不变量与 Fail-Closed 边界规则
1. **参数 Fail-Closed**：
   - `sessionId.trim().isEmpty`、`workloadId.trim().isEmpty`、`totalDurationUs <= 0`、`targetChunkDurationUs <= 0`、`minChunkDurationUs <= 0`、`minChunkDurationUs > targetChunkDurationUs`、`maxChunks <= 0` 一律抛 `ArgumentError`；
   - 当按 `targetChunkDurationUs` 切分后片数超过 `maxChunks` 时，自动放大步长 `effectiveChunkUs = (totalDurationUs + maxChunks - 1) ~/ maxChunks` 以保证分片数严格 `<= maxChunks` 且完整覆盖 `[0, totalDurationUs)`。
2. **微秒全覆盖不变量**：
   - 若尾片时长 `< minChunkDurationUs` 且已有至少 1 个前序分片，将尾片并入最后一片；
   - 恒满足：`chunks.isNotEmpty`、`chunks.first.startUs == 0`、`chunks.last.endUs == totalDurationUs`、任意相邻 `chunks[i - 1].endUs == chunks[i].startUs`、`coveredDurationUs == totalDurationUs`、`jobId == '${workloadId.trim()}-chunk-${index.toString().padLeft(4, '0')}'`。
3. **无超订与策略不变量**：
   - 委托 `ComputeSessionDispatcher.dispatchBatch` 进行批量槽位路由，GPL 污染节点（`gplBlocked == true`）永不被选中，远端槽位满后剩余分片自动诚实回退 `ComputeExecutionMode.localFallback`；
   - `directRtcAvailable` 恒为 `false`，`verifiedOnLinuxOnly` 恒为 `true`；
   - `toJson()` 双次 `jsonEncode` 字节完全一致，且 `toJobRequirements()` 可直接传入 `ComputeSessionCoordinator.submitJobs(...)` 零重复 ID 冲突。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 等长切分、短尾片合并与多节点无超订均衡 | 验证 `[0, totalDurationUs)` 零缺口零重叠全覆盖、尾片 `< minChunkDurationUs` 自动并入前片、双 LGPL 节点按空闲槽位分配、GPL 节点被跳过、超额分片回退 `localFallback` |
| T2 | `maxChunks` 上限自动步长扩张与 `standalone` 全量本地回退 | 长时长超出 `maxChunks` 时分片数严格 `<= maxChunks` 且仍全覆盖；`standalone` 角色全部回退 `localFallback` |
| T3 | Fail-Closed 参数校验矩阵 | 空白 `sessionId`/`workloadId`、非正 `totalDurationUs`/`targetChunkDurationUs`/`minChunkDurationUs`/`maxChunks`、`minChunkDurationUs > targetChunkDurationUs` 均抛 `ArgumentError` |
| T4 | 端到端衔接 `ComputeSessionCoordinator.submitJobs` 与确定性 `toJson()` | `plan.toJobRequirements()` 直接提交 `ComputeSessionCoordinator.submitJobs` 成功；`schema == 'studio.computeWorkloadPartition.v1'`、`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`，双次 `jsonEncode` 字节完全一致 |

编码阶段验证命令：
- `rg -n "dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui" packages/studio_peer_ui/lib/compute_workload_partition_planner.dart`（0 命中）
- `dart analyze packages/studio_peer_ui/lib/compute_workload_partition_planner.dart packages/studio_peer_ui/test/compute_workload_partition_planner_20261218_test.dart`（0 issues）
- `(cd packages/studio_peer_ui && flutter test --no-pub test/compute_workload_partition_planner_20261218_test.dart test/compute_session_coordinator_20261218_test.dart)`（全绿，仅限云端 Linux 本地纯 Dart 验证）

---

## 5. 红线与边界
- **不改**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/`、冻结测试、`packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、`packages/studio_peer_io/`、`packages/studio_editor_ui/`、字幕导出、音频与编辑器逆操作主路径。
- **不重试直接 RTC**：`directRtcAvailable == false` 恒成立。

---

## 6. 自审清单

| 检查项 | 结论 |
| --- | --- |
| 引用的既有 API（`ComputeSessionDispatcher.dispatchBatch`、`ComputeSessionCoordinator.submitJobs`、`ComputeCapabilityRouter`）是否已对照 `ae72acae` 实码核实？ | 是。 |
| 是否纯 Dart 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`？ | 是。 |
| 是否与 Batch 13（`dc8056c0`）及四位队友所有分支零文件冲突？ | 是（独立新文件 + 独立测试，零改 barrel）。 |
| 是否守住 `directRtcAvailable == false` 与诚实口径（不宣称六端真机验收）？ | 是。 |
| 本次提交是否零产品代码、零测试代码、未推送？ | 是，仅新增本文档。 |

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch14-plan-20261218.md` | 全文新增 | XD10 同会话计算调度仅有既定任务路由，缺少将连续时间线计算负载确定性切分为微秒分片并按跨设备槽位均衡规划的纯 Dart 计划器 | 基于 `ae72acae` 起草纯 Dart `ComputeWorkloadPartitionPlanner` 规划（`studio.computeWorkloadPartition.v1`，3 文件、T1–T4 TDD 用例、微秒全覆盖与 `directRtcAvailable == false` 不变量）；纯文档、零产品代码、未推送 | 推进 XD10 同会话跨设备计算调度闭环；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `cross-platform-batch14-plan-20261218.md` | §7 R2 编码基线记录 | 规划阶段基线 `ae72acae`（未编码） | 四家互审 4/4 通过后，基于最新主线 `8e484c1b`（已含跨端 Batch 13 `4e09b1b9` 与 UI Batch 10 `8e484c1b`）按 TDD 先红后绿完成 `compute_workload_partition_planner.dart` 与 `compute_workload_partition_planner_20261218_test.dart`（T1–T4） | 按四家约定基于最新主线完成 Stage 3–4 编码与 Linux 本地复测 |
