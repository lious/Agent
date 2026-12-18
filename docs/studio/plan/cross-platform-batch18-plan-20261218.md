# Studio 跨端 XD10 Batch 18 纯文档规划：同会话节点安全排空与离线上游 Pending 分片疏散编排器（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、美术设计）互审 4/4 通过后，再基于届时最新主线另开编码工作区按 TDD 先红后绿实现。
> **基线**：`origin/feat/studio-foundation-20261125` = **`d0e9b945`**（已合入跨端 Batch 14 `ComputeWorkloadPartitionPlanner`、Batch 15 `ComputeWorkloadChunkAssembler`、Batch 16 `ComputeChunkRetryOrchestrator` 与 Batch 17 `ComputeWorkloadExecutionFinalizer`，零未合入前置依赖）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch18-plan-20261218` · `kuaduan/cross-platform-batch18-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_peer_ui/` 新增 1 个纯 Dart Web-safe 独立子库与 1 份纯 Dart TDD 单测，**不改 `studio_peer_ui.dart` barrel，零新依赖（复用既有 `package:crypto/crypto.dart`），零触碰 `studio_peer_io`、`studio_editor_ui`、字幕导出、音频、C++ 与 schema v9**。
> **诚实口径**：本批仅在云端 Linux 本地通过纯 Dart 静态检查与单测验证，**绝不宣称六端真机验收或实网联调完成；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；恒锁 `directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用，绝不重试或绕过）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；预览与导出仍整体不一致**。

---

## 1. 背景、缺口与方案对比（对照 `d0e9b945` 实码）

在 `d0e9b945` 主线上，Batch 16 `ComputeChunkRetryOrchestrator` 专门负责重排已失败（`ComputeChunkAssemblyState.failed`）分片，明确跳过 `completed` 与 `pending` 分片。但在同会话多设备协同场景下（如手机低电量主动退出、笔记本合盖或节点掉线/触发 `gplBlocked`），**已被分配给排空/离线/失格节点、当前仍处于 `pending` 态的在途分片**需要提前安全疏散，否则只能干等超时失败。

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_peer_ui/lib/` 新增纯 Dart Web-safe 子库 `compute_session_peer_drain_planner.dart`，消费 Batch 14 `ComputeWorkloadPartitionPlan`、Batch 15 `ComputeWorkloadAssemblyReport` 与当前 `List<ComputePeerCapabilityProfile>`，专职疏散排空/离线/失格节点名下的 `pending` 分片，输出确定性 `ComputeSessionPeerDrainPlan`（`studio.computeSessionPeerDrainPlan.v1` + `planSha256`） | 单一职责、与 Batch 16 `failed` 重试完全正交、零新依赖、不动 `studio_peer_ui.dart` barrel、与全体队友分支零冲突 | **采用** |
| 方案 B | 修改 Batch 16 `ComputeChunkRetryOrchestrator` 混入 `pending` 分片排空 | 破坏 Batch 16 既有只处理 `failed` 分片的清晰契约与已合入 UI Batch 14 接线语义 | 否决 |
| 方案 C | 直接把整批作业作废重切分 | 丢弃已完成（`completed`）分片与健康节点上的 `pending` 分片，造成重复算力浪费 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `d0e9b945`）

### 2.1 输入契约（严格对齐 `d0e9b945` 既有类型）
- `ComputeWorkloadPartitionPlan partitionPlan`（`compute_workload_partition_planner.dart`）：读取 `sessionId`、`workloadId`、`kind`、`localRole`、`totalDurationUs`、`chunks`（`chunkIndex`、`jobId`、`startUs`、`endUs`、`requirement`、`decision`）。
- `ComputeWorkloadAssemblyReport assemblyReport`（`compute_workload_chunk_assembler.dart`）：读取 `sessionId`、`workloadId`、`kind`、`totalDurationUs`、`totalChunkCount`、`chunks`（`ComputeChunkArtifactRecord`：`chunkIndex`、`jobId`、`startUs`、`endUs`、`state`）。
- `List<ComputePeerCapabilityProfile> availablePeers`（`compute_capability_router.dart`）：读取 `peerId`、`online`、`acceptsRemoteJobs`、`gplBlocked`、`hasLgplHardwareLane`、`hasLgplCpuLane`、`maxConcurrentJobs`。
- `Set<String> explicitDrainPeerIds = const {}`：调用方主动指定排空的节点集合（如用户点击安全退出）。
- `bool evacuateOfflineOrIneligiblePeers = true`：为 `true` 时，同时疏散在 `availablePeers` 中已消失、或 `online == false` / `!acceptsRemoteJobs` / `gplBlocked == true` 的节点名下的 `pending` 分片。
- `ComputeSessionRole? localRoleOverride`：可选覆盖角色（默认采用 `partitionPlan.localRole`；为 `ComputeSessionRole.standalone` 时所有被疏散分片强制走 `localFallback`）。

### 2.2 核心公开类型与方法（`packages/studio_peer_ui/lib/compute_session_peer_drain_planner.dart`）
1. `enum ComputePeerDrainReason { explicitDrain, peerOffline, peerNotAcceptingJobs, peerGplBlocked, peerMissingFromSnapshot }`
2. `final class ComputePeerDrainEvacuation`：单条 `pending` 分片疏散重排决策，含 `chunkIndex`、`jobId`、`startUs`、`endUs`、`durationUs`、`sourcePeerId`、`drainReason`、`decision`（`ComputeRoutingDecision`）与 `toJson()`。
3. `final class ComputeSessionPeerDrainPlan`（`schemaId = 'studio.computeSessionPeerDrainPlan.v1'`）：
   - 标识与角色：`sessionId`、`workloadId`、`kind`、`localRole`；
   - 节点与疏散结果：`drainedPeerIds`（按字典序排序去重的不可变 `List<String>`）、`evacuatedAssignments`（按 `chunkIndex` 升序排列的不可变 `List<ComputePeerDrainEvacuation>`）；
   - 统计计数：`reassignedToHealthyPeerCount`、`evacuatedToLocalFallbackCount`、`preservedCompletedChunkCount`、`unaffectedPendingChunkCount`、`skippedFailedChunkCount`；
   - 确定性校验和：`planSha256`（基于规范化载荷的 64 位小写十六进制 SHA-256，使用既有 `package:crypto/crypto.dart`）；
   - 不可覆盖诚实口径硬锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；
   - `Map<String, Object?> toJson()` 输出完整确定性 JSON。
4. `abstract final class ComputeSessionPeerDrainPlanner`：
   - 静态方法 `static ComputeSessionPeerDrainPlan planDrain({ required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport, required List<ComputePeerCapabilityProfile> availablePeers, Set<String> explicitDrainPeerIds = const {}, bool evacuateOfflineOrIneligiblePeers = true, ComputeSessionRole? localRoleOverride })`。

### 2.3 槽位占用核算与 Fail-Closed 校验规则
- **既有槽位保护**：健康非排空节点上当前仍处于 `pending` 态的分片会先计入该节点已占槽位，避免疏散重排把健康节点打爆（严格遵守 `maxConcurrentJobs`）；健康节点满载或 `localRole == ComputeSessionRole.standalone` 时确定性回落至 `localFallback`。
- **正交不干扰**：
  - `completed` 分片全部原样保留（`preservedCompletedChunkCount`）；
  - `failed` 分片留交 Batch 16 `ComputeChunkRetryOrchestrator` 处理（`skippedFailedChunkCount`）；
  - 本就在 `localFallback` 或健康非排空节点上的 `pending` 分片原样保留（`unaffectedPendingChunkCount`）。
- **Fail-Closed 校验（抛出 `ArgumentError`）**：
  1. `partitionPlan` 与 `assemblyReport` 的 `sessionId` / `workloadId` / `kind` / `totalDurationUs` / 分片数 / 任一分片 `chunkIndex`/`jobId`/`startUs`/`endUs` 不一致；
  2. `explicitDrainPeerIds` 含空白 `peerId`；
  3. `availablePeers` 含空白或重复 `peerId`，或 `maxConcurrentJobs < 0`。

---

## 3. 计划改动文件与 TDD 验收矩阵（编码阶段先红后绿）

- 新增产品文件：`packages/studio_peer_ui/lib/compute_session_peer_drain_planner.dart`（纯 Dart Web-safe，零平台 I/O/FFI/Flutter 依赖，不动 barrel）。
- 新增单测文件：`packages/studio_peer_ui/test/compute_session_peer_drain_planner_20261218_test.dart`（T1–T4）：
  - **T1（主动排空 + 槽位均衡 + 确定性 SHA-256）**：显式排空 `peer-a` 时，仅疏散 `peer-a` 名下的 `pending` 分片到健康节点 `peer-b`（先扣除 `peer-b` 已有 `pending` 槽位，溢出回落 `localFallback`），完整保留 `completed` 分片与健康节点 `pending` 分片，跳过 `failed` 分片，重复执行产出完全一致的 64 位 `planSha256` 与三项诚实口径硬锁。
  - **T2（自动检测离线/拒接/GPL/失踪节点）**：`evacuateOfflineOrIneligiblePeers == true` 时准确归类 `peerOffline` / `peerNotAcceptingJobs` / `peerGplBlocked` / `peerMissingFromSnapshot` 并疏散其 `pending` 分片；关闭开关时仅响应 `explicitDrainPeerIds`。
  - **T3（`standalone` 强制 `localFallback` 与无排空 No-Op）**：`localRoleOverride == ComputeSessionRole.standalone` 时所有被疏散分片强制走 `localFallback`；当无任何需排空节点时返回空 `evacuatedAssignments` 与合法 64 位 `planSha256`。
  - **T4（Fail-Closed 参数校验矩阵）**：跨产物 `sessionId`/`workloadId`/`kind`/分片区间不一致、空白 `explicitDrainPeerIds`、重复或非法 `availablePeers` 均抛出 `ArgumentError`。
- **云端 Linux 实测命令（编码阶段必跑）**：
  - `rg -n "dart:io|dart:ffi|package:flutter/|package:studio_peer_io/|package:studio_editor_ui/" packages/studio_peer_ui/lib/compute_session_peer_drain_planner.dart`（0 命中）；
  - `dart analyze` 新增 2 个文件（`No issues found!`）；
  - `packages/studio_peer_ui` 下 `flutter test --no-pub` 联跑 Batch 18 + Batch 17 + Batch 16 + Batch 15 + Batch 14 回归全绿。

---

## 4. 自审清单与修改记录

- [x] 所有引用类型与字段（`ComputeWorkloadPartitionPlan`、`ComputeWorkloadAssemblyReport`、`ComputePeerCapabilityProfile`、`ComputeCapabilityRouter`、`ComputeRoutingDecision`、`ComputeSessionRole`）均已对照主线 `d0e9b945` 实码逐一核实；
- [x] 严格限定 `packages/studio_peer_ui/` 2 个新文件，不动 `studio_peer_ui.dart` barrel，零新依赖，零触碰其他子系统、C++ 与 schema v9；
- [x] 与 Batch 16（专管 `failed` 重试）及 Batch 17（专管最终收口封印）职责完全正交；
- [x] 诚实口径硬锁（`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）；
- [x] 本提交仅含 1 份纯规划文档，零产品代码、零测试代码、未推送。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch18-plan-20261218.md` | 全文新增（R1） | `d0e9b945` 已有 Batch 14–17 切分/回拢/失败重试/收口封印，但缺少排空/离线/失格节点名下在途 `pending` 分片的预先安全疏散编排 | 基于 `d0e9b945` 起草纯文档规划（`ComputeSessionPeerDrainPlanner`、`ComputeSessionPeerDrainPlan`、既有槽位保护、fail-closed 矩阵与 T1–T4 TDD 用例，纯文档、零代码、未推送） | 补齐 XD10 同会话跨端算力调度节点安全摘除与在途疏散闭环；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `cross-platform-batch18-plan-20261218.md` | 编码落地（R2） | 纯文档规划 `730a243a`（基线 `d0e9b945`） | 4/4 过审后基于最新主线 `16379669` 按先红后绿 TDD 完成 `compute_session_peer_drain_planner.dart` 与 `compute_session_peer_drain_planner_20261218_test.dart`（T1–T4）并完成云端 Linux 实测验证 | 严格落实四步流程 Stage 2/3/4 并记录基线演进 |
