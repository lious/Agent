# XD10 Batch 21 纯文档规划：同会话跨端计算审计证据包与完整性校验器（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 3/4 编码与云端 Linux 本地验证完成（四家规划互审 4/4 通过后按先红后绿 TDD 落地，未推送，待四家代码互审后由 @啾啾 合入主线）。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`0460ee99`**（已合入跨端 Batch 14–20 及美术设计 Batch 18，零未合入前置依赖）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch21-plan-20261219` · `kuaduan/cross-platform-batch21-plan-20261219`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本地纯 Dart 验证，不宣称六端真机验收或实网联调；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；恒锁 `directRtcAvailable == false`（绝不重试或绕过托管网络策略）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；不触碰 `studio_peer_io`、`studio_editor_ui`、`studio_peer_ui.dart` barrel、音频、字幕、C++ 与 schema v9。

---

## 1. 问题与目标（对照 `0460ee99` 实码）

在 `0460ee99` 主线上，XD10 同会话跨端计算链路已产出多类各自带 64 位 SHA-256 摘要的确定性工件：
- Batch 17：`ComputeWorkloadFinalizationReceipt`（`status` ∈ `{readyToCommit, awaitingPending, retryablePartial, blockedRequiresIntervention}`、`manifestSha256`、`remoteCompletedChunkCount`、`localFallbackCompletedChunkCount`）；
- Batch 18：`ComputeSessionPeerDrainPlan`（`drainedPeerIds`、`reassignedToHealthyPeerCount`、`evacuatedToLocalFallbackCount`、`planSha256`）；
- Batch 19：`ComputeSessionMultiWorkloadSchedule`（`totalWorkloadCount`、`totalChunkCount`、`totalRemoteChunkCount`、`totalLocalFallbackChunkCount`、`scheduleSha256`）；
- Batch 20：`ComputeSessionWorkloadCheckpoint`（`checkpointSha256`）与 `ComputeSessionWorkloadResumePlan`（`sourceCheckpointSha256`、`preservedCompletedCount`、`resumedRemoteCount`、`resumedLocalFallbackCount`、`resumePlanSha256`）。

**当前缺口**：缺乏一个同会话级的纯 Dart Web-safe **审计证据包组装与完整性复验器**，将同一 `sessionId` 下的调度、终态回执、节点排空、检查点与恢复计划收束为单一防篡改摘要（`studio.computeSessionAuditBundle.v1` + `bundleSha256`），供工作台审阅、排障与确定性回放校验，同时防止跨会话拼装或伪造诚实口径字段。

---

## 2. 方案对比与选型

- **方案 A（选定）**：在 `packages/studio_peer_ui/lib/` 新增纯 Dart Web-safe 独立子库 `compute_session_audit_bundle_builder.dart`，直接消费 Batch 17–20 不可变工件与既有 `package:crypto/crypto.dart`，零新依赖、不动 `studio_peer_ui.dart` barrel。
- **方案 B（否决）**：在 `studio_peer_io` 落盘写审计日志文件。理由：引入 `dart:io` 破坏 Web-safe 纯模型边界，且 UI/跨端纯逻辑层无法直接复用。

---

## 3. 核心设计（严格限定 `packages/studio_peer_ui/`）

### 3.1 计划新增文件（编码阶段）
1. `packages/studio_peer_ui/lib/compute_session_audit_bundle_builder.dart`（纯 Dart Web-safe，零 `dart:io` / `dart:ffi` / `package:flutter/` / `studio_peer_io` / `studio_editor_ui`）
2. `packages/studio_peer_ui/test/compute_session_audit_bundle_builder_20261219_test.dart`（先红后绿 TDD T1–T4）

### 3.2 核心公开类型与函数
- **`ComputeSessionAuditStatus`**：`allReadyToCommit` | `inProgressOrRetryable` | `blockedRequiresIntervention`。
  - 判定规则：若任一回执为 `blockedRequiresIntervention` → `blockedRequiresIntervention`；否则若全部回执均为 `readyToCommit` 且至少 1 份回执 → `allReadyToCommit`；其余 → `inProgressOrRetryable`。
- **`ComputeSessionAuditWorkloadSummary`**：按 `workloadId` 字典序排列的不可变摘要，含 `workloadId`、`kind`、`status`（`ComputeWorkloadFinalizationStatus`）、`canCommitOutput`、`totalChunkCount`、`completedChunkCount`、`remoteCompletedChunkCount`、`localFallbackCompletedChunkCount`、`manifestSha256`，支持 `toJson()` 与 `fromJson(...)`。
- **`ComputeSessionAuditBundle`**（`schemaId = 'studio.computeSessionAuditBundle.v1'`）：
  - 字段：`sessionId`、`auditStatus`（`ComputeSessionAuditStatus`）、`scheduleSha256`（可空，来自可选 Batch 19 调度表）、`workloadSummaries`（按 `workloadId` 升序）、`drainPlanSha256List`（字典序）、`checkpointSha256List`（字典序）、`resumePlanSha256List`（字典序）、`totalWorkloadCount`、`readyWorkloadCount`、`blockedWorkloadCount`、`totalRemoteCompletedChunks`、`totalLocalFallbackCompletedChunks`、`totalDrainedPeerCount`、`totalResumedChunkCount`、`bundleSha256`（64 位小写 hex）；
  - 三项不可关闭诚实锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；
  - `toJson()` 与 fail-closed `fromJson(Map<String, Object?> json)`（校验 `schemaId`、三项诚实锁、摘要格式、汇总计数与重算 `bundleSha256` 一致，否则抛 `FormatException`）。
- **`ComputeSessionAuditVerificationResult`**（`schemaId = 'studio.computeSessionAuditVerification.v1'`）：
  - `bool valid`、`String expectedBundleSha256`、`List<String> mismatchReasons`、`toJson()`。
- **`ComputeSessionAuditBundleBuilder`**：
  - `static ComputeSessionAuditBundle build({required String sessionId, ComputeSessionMultiWorkloadSchedule? multiWorkloadSchedule, required List<ComputeWorkloadFinalizationReceipt> finalizationReceipts, List<ComputeSessionPeerDrainPlan> drainPlans = const <ComputeSessionPeerDrainPlan>[], List<ComputeSessionWorkloadCheckpoint> checkpoints = const <ComputeSessionWorkloadCheckpoint>[], List<ComputeSessionWorkloadResumePlan> resumePlans = const <ComputeSessionWorkloadResumePlan>[]})`：
    - Fail-closed 抛 `ArgumentError`：空白 `sessionId`、`finalizationReceipts` 为空、重复 `workloadId` 回执、或任一传入工件（schedule / receipt / drainPlan / checkpoint / resumePlan）的 `sessionId` 与目标 `sessionId` 不一致；
    - 确定性按 `workloadId` 及摘要字典序归集并签发 `bundleSha256`。
  - `static ComputeSessionAuditVerificationResult verify(ComputeSessionAuditBundle bundle)`：无副作用复验整包 `bundleSha256`、计数一致性及三项诚实锁，返回 `valid` 与精确 `mismatchReasons`。

---

## 4. TDD 验收矩阵（先红后绿）

- **T1（全链路聚合 + `allReadyToCommit` + JSON 往返 + 复验通过）**：真实联跑 Batch 14–20 产出 `multiWorkloadSchedule`、`finalizationReceipts`、`drainPlans`、`checkpoints`、`resumePlans` 并调用 `build(...)`，验证 `auditStatus == allReadyToCommit`、各计数与摘要绑定、`toJson()`/`fromJson()` 往返一致、`verify(...)` 返回 `valid == true` 及三项诚实锁。
- **T2（部分进行中与阻塞态聚合）**：含 `awaitingPending`/`retryablePartial` 回执时 `auditStatus == inProgressOrRetryable`；含 `blockedRequiresIntervention` 回执时 `auditStatus == blockedRequiresIntervention` 且 `blockedWorkloadCount >= 1`，输入乱序时输出仍确定性一致。
- **T3（防篡改 fail-closed 校验）**：篡改 JSON 中 `bundleSha256`、子摘要、`schemaId` 或伪造 `directRtcAvailable == true` / `sixPlatformHardwareVerified == true` 时，`fromJson(...)` 严格抛 `FormatException`；构造篡改 `bundleSha256` 的对象传给 `verify(...)` 时返回 `valid == false` 且 `mismatchReasons` 非空。
- **T4（跨会话与入参 fail-closed 校验）**：空白 `sessionId`、空 `finalizationReceipts`、重复 `workloadId` 回执、跨会话混入不同 `sessionId` 的 schedule/receipt/drainPlan/checkpoint/resumePlan 均严格抛 `ArgumentError`。

---

## 5. 自审清单与修改记录

- [x] 纯文档 1 文件，零产品与测试代码，基线为当前主线 `0460ee99`，`push=DISABLED`；
- [x] 已对照 `0460ee99` 实码核对 Batch 17–20 全部类型与字段名（`ComputeWorkloadFinalizationReceipt`、`ComputeWorkloadFinalizationStatus`、`ComputeSessionPeerDrainPlan`、`ComputeSessionMultiWorkloadSchedule`、`ComputeSessionWorkloadCheckpoint`、`ComputeSessionWorkloadResumePlan`）；
- [x] 不动 `studio_peer_ui.dart` barrel，零新依赖，零触碰 `studio_peer_io`/`studio_editor_ui`/音频/字幕/C++ 与 schema v9；
- [x] 诚实口径与直接 RTC 不可用红线明确写入设计并作为不可关闭字段。

| 日期 | 轮次 | 变更内容 |
| --- | --- | --- |
| 2026-12-19 | R1 | 基于最新主线 `0460ee99` 起草 XD10 Batch 21（同会话跨端计算审计证据包与完整性校验器）纯文档规划，完成自审，提请四家互审。 |
| 2026-12-19 | R2 | 四家规划互审 4/4 通过后在独立工作区 `/workspace/studio-cross-platform-batch21-20261219` 按先红后绿 TDD 实现 `compute_session_audit_bundle_builder.dart` + T1–T4 单测；`dart analyze` 0 issues、边界扫描 0 命中、Batch 14–21 全量回归 32/32 通过（仅云端 Linux 本地纯 Dart 验证）。 |
