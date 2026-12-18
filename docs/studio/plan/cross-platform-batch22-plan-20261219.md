# XD10 Batch 22 纯文档规划：同会话跨端计算审计信封与跨设备交接对比器（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`b0efd707`**（已合入跨端 XD10 Batch 21 `f0eaa213` 与美术设计 P0 UI Batch 19 `1596a44c`，零未合入前置依赖）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch22-plan-20261219` · `kuaduan/cross-platform-batch22-plan-20261219`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本地纯 Dart 验证，不宣称六端真机验收或实网联调；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；恒锁 `directRtcAvailable == false`（绝不重试或绕过托管网络策略）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`；不动 `studio_peer_ui.dart` barrel，零新依赖，零触碰 `studio_peer_io`/`studio_editor_ui`/音频/字幕/C++ 与 schema v9。

---

## 1. 问题与目标（对照 `b0efd707` 实码）

在 `b0efd707` 主线上，Batch 21（`packages/studio_peer_ui/lib/compute_session_audit_bundle_builder.dart`）已实现同会话 `ComputeSessionAuditBundle` 组装与无副作用 `verify(...)`。但在同一会话内多设备协同调度与主备交接时，仍存在两项确定性校验缺口：
1. **自包含标准化传输信封缺失**：缺少对已通过 `verify(...)` 的 `ComputeSessionAuditBundle` 做规范化 UTF-8 JSON 封装（含 `envelopeByteLength`、`envelopeSha256`）并在接收端按 `expectedEnvelopeSha256` / `expectedBundleSha256` 双摘要交叉复验的纯 Dart Web-safe 闭环；
2. **同会话多快照交接单调性对比缺失**：当协调端或工作端先后产出两份同会话审计包（`baseline` 与 `candidate`）时，缺少无副作用的差异核验器来识别新增/丢失工作负载、状态推进/回退（如已 `readyToCommit` 回退为未完成或 `blocked`）、已封口 `manifestSha256` 漂移以及 `isMonotonicSafe` 交接安全判定。

---

## 2. 方案对比与选型

- **方案 A（选定）**：在 `packages/studio_peer_ui/lib/` 新增纯 Dart Web-safe 独立子库 `compute_session_audit_handoff_comparator.dart`，直接消费 Batch 21 的 `ComputeSessionAuditBundle` / `ComputeSessionAuditBundleBuilder.verify(...)` 与既有 `package:crypto/crypto.dart`，零新依赖、不动 `studio_peer_ui.dart` barrel。
- **方案 B（否决）**：在 `studio_peer_io` 直接落盘保存历史审计快照并做文件 diff。理由：引入 `dart:io` 破坏 Web-safe 纯模型边界，且无法被工作台纯逻辑层复用。

---

## 3. 核心设计（严格限定 `packages/studio_peer_ui/`）

### 3.1 计划新增文件（编码阶段）
1. `packages/studio_peer_ui/lib/compute_session_audit_handoff_comparator.dart`（纯 Dart Web-safe，零平台 I/O 或 UI 框架依赖）
2. `packages/studio_peer_ui/test/compute_session_audit_handoff_comparator_20261219_test.dart`（先红后绿 TDD T1–T4）

### 3.2 核心公开类型与函数
- **`ComputeSessionAuditEnvelope`**（`schemaId = 'studio.computeSessionAuditEnvelope.v1'`）：
  - 字段：`bundle`（已通过 `ComputeSessionAuditBundleBuilder.verify(...)` 的 `ComputeSessionAuditBundle`）、`envelopeJson`（确定性 UTF-8 JSON 文本）、`envelopeByteLength`（UTF-8 字节长度）、`envelopeSha256`（64 位小写 hex）；
  - 三项不可关闭诚实锁：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`。
- **`ComputeSessionAuditHandoffComparison`**（`schemaId = 'studio.computeSessionAuditHandoffComparison.v1'`）：
  - 字段：`sessionId`、`baselineBundleSha256`、`candidateBundleSha256`、`identical`（`bool`）、`baselineStatus`、`candidateStatus`、`addedWorkloadIds`、`removedWorkloadIds`、`progressedWorkloadIds`、`regressedWorkloadIds`、`manifestDigestDriftWorkloadIds`（均按字典序升序）、`deltaReadyWorkloadCount`、`deltaBlockedWorkloadCount`、`deltaRemoteCompletedChunks`、`deltaLocalFallbackCompletedChunks`、`isMonotonicSafe`（`removedWorkloadIds.isEmpty && regressedWorkloadIds.isEmpty && manifestDigestDriftWorkloadIds.isEmpty`）、`comparisonSha256`（64 位小写 hex）；
  - 三项不可关闭诚实锁及 `toJson()`。
- **`ComputeSessionAuditHandoffComparator`**：
  - `static ComputeSessionAuditEnvelope encodeEnvelope(ComputeSessionAuditBundle bundle)`：
    - 入口先调用 `ComputeSessionAuditBundleBuilder.verify(bundle)`，非法或已篡改包 fail-closed 抛 `ArgumentError`；
    - 产出确定性 `envelopeJson`、`envelopeByteLength` 与 `envelopeSha256`。
  - `static ComputeSessionAuditEnvelope decodeAndVerifyEnvelope(String envelopeJson, {String? expectedEnvelopeSha256, String? expectedBundleSha256})`：
    - 纯函数无副作用、全链路 fail-closed 抛 `FormatException`：校验 `expectedEnvelopeSha256`（若提供）、JSON 语法与结构、`schema == 'studio.computeSessionAuditEnvelope.v1'`、三项诚实锁不得伪造、内嵌 `bundle` 通过 `ComputeSessionAuditBundle.fromJson(...)` 全量防篡改复验以及 `expectedBundleSha256`（若提供）一致。
  - `static ComputeSessionAuditHandoffComparison compare({required ComputeSessionAuditBundle baseline, required ComputeSessionAuditBundle candidate})`：
    - 入口对 `baseline` 与 `candidate` 均跑 `ComputeSessionAuditBundleBuilder.verify(...)`，任一非法或两者 `sessionId` 不一致时 fail-closed 抛 `ArgumentError`；
    - 逐 `workloadId` 判定新增、丢失、推进（从未就绪进入 `readyToCommit` 或完成分片数严格增加且未降级）、回退（从 `readyToCommit` 降级、进入 `blockedRequiresIntervention`、或完成分片数减少）以及已封口 `manifestSha256` 漂移（两者均非空且摘要不等），并签发确定性 `comparisonSha256`。

---

## 4. TDD 验收矩阵（先红后绿）

- **T1（信封编解码往返 + 双摘要交叉校验 + 相同快照对比）**：真实联跑 Batch 17–21 生成 `ComputeSessionAuditBundle`，`encodeEnvelope -> decodeAndVerifyEnvelope` 验证 `envelopeSha256`、`envelopeByteLength`、双摘要校验与三项诚实锁；同包 `compare(baseline, candidate)` 返回 `identical == true`、`isMonotonicSafe == true`、所有差异列表为空。
- **T2（单调推进与非单调回退/丢失/摘要漂移检出）**：
  - 正常推进场景（`inProgressOrRetryable -> allReadyToCommit` + 新增工作负载）：`isMonotonicSafe == true`、`progressedWorkloadIds` 与 `addedWorkloadIds` 精确命中、delta 计数准确；
  - 异常交接场景（丢失工作负载、已就绪回退为未就绪或阻塞、已封口 `manifestSha256` 漂移）：`isMonotonicSafe == false`，`removedWorkloadIds` / `regressedWorkloadIds` / `manifestDigestDriftWorkloadIds` 逐项精确命中且按字典序排序。
- **T3（信封防篡改 fail-closed）**：向 `encodeEnvelope` 传入已篡改 `bundle` 抛 `ArgumentError`；向 `decodeAndVerifyEnvelope` 传入篡改正文/摘要/schema、伪造诚实锁（如 `directRtcAvailable: true`）、`expectedEnvelopeSha256` 或 `expectedBundleSha256` 失配、非法 JSON，均 fail-closed 抛 `FormatException`。
- **T4（对比入口跨会话与非法包 fail-closed）**：`compare` 传入不同 `sessionId` 的两份包，或传入被篡改的 `baseline` / `candidate`，均严格抛 `ArgumentError`。

---

## 5. 自审清单与修改记录

- [x] 纯文档 1 文件，零产品与测试代码，基线为最新主线 `b0efd707`，`push=DISABLED`；
- [x] 已对照 `b0efd707` 实码核对 Batch 21 全部类型与接口（`ComputeSessionAuditBundle`、`ComputeSessionAuditBundleBuilder.verify(...)`、`ComputeSessionAuditStatus`、`ComputeSessionAuditWorkloadSummary`）；
- [x] 不动 `studio_peer_ui.dart` barrel，零新依赖，零触碰 `studio_peer_io`/`studio_editor_ui`/音频/字幕/C++ 与 schema v9；
- [x] 诚实口径与直接 RTC 不可用红线明确写入设计并作为不可关闭字段。

| 日期 | 轮次 | 变更内容 |
| --- | --- | --- |
| 2026-12-19 | R1 | 基于最新主线 `b0efd707` 起草 XD10 Batch 22（同会话跨端计算审计信封与跨设备交接对比器）纯文档规划，完成自审，提请四家互审。 |

## R2 落地与实测记录（2026-12-19，基线 `f01e55a6`）
- 已基于最新主线 **`f01e55a6`** 在独立工作区 `/workspace/studio-cross-platform-batch22-20261219`（分支 `kuaduan/cross-platform-batch22-20261219`，`push=DISABLED`）严格按先红后绿 TDD 落地：
  - `packages/studio_peer_ui/lib/compute_session_audit_handoff_comparator.dart`（纯 Dart Web-safe，直接对接 `ComputeSessionAuditBundleBuilder.verify`、`ComputeSessionAuditWorkloadSummary` 与 `ComputeWorkloadFinalizationStatus` 四态单调序 `blockedRequiresIntervention < retryablePartial < awaitingPending < readyToCommit`）；
  - `packages/studio_peer_ui/test/compute_session_audit_handoff_comparator_20261219_test.dart`（T1–T4 全绿）；
  - 不动 `studio_peer_ui.dart` barrel，零新增依赖，静态边界扫描 `0` 命中。
