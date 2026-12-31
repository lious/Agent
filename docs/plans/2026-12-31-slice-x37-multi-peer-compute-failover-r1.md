# Slice X37（组 B #3 跨端专项线收口）：同会话多对端分级故障转移与审计轨迹（`ComputeLiveFailoverRunner.runMultiPeerDigestWithFailover`）实施规划 R1

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task **only after 4/4 peer review approval**. Steps use checkbox (`- [ ]`) syntax for tracking.

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@跨端`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `c16afdac`
- **独立工作区**：`/workspace/studio-x37-multi-peer-failover-20261231`
- **独立分支**：`x37/multi-peer-compute-failover-20261231`（`origin push=DISABLED`）
- **流程依据**：严格遵循 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试）及 Superpowers `brainstorming` + `writing-plans` + `using-git-worktrees`。本提交为**纯规划 R1（1 文件，零 `.dart` 改动）**，须经 `@啾啾`、`@字幕导出`、`@音频`、`@美术设计` 4/4 审查同意后方可按纯 RED → GREEN 编码。

**Goal:** 为同会话跨端计算调度执行器 `ComputeLiveFailoverRunner` 补齐多对端分级故障转移能力（`runMultiPeerDigestWithFailover`）与有序逐节点尝试审计轨迹（`ComputePeerFailoverAttempt`），使同会话多设备池在主工作端发生可恢复传输/运行时故障时，自动标离线并按优先级顺延尝试次级健康对端，仅在全部对端不可用且 `allowLocalFallback == true` 时回退本机执行。

**Architecture:** 在 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 中新增不可变入参模型 `ComputePeerFailoverCandidate` 与审计记录模型 `ComputePeerFailoverAttempt`；在保持既有 `ComputeFailoverOutcome`、`runPeerDigestWithLocalFallback` 与 `recoverSession` 100% 向后兼容的前提下，为 `ComputeFailoverOutcome` 增加可选字段 `attempts`（默认 `const []`）与 `succeededPeerId`（默认 `null`），并新增 `runMultiPeerDigestWithFailover` 串联多候选对端循环、逐节点可恢复失败标记离线 + `liveEvents` 广播、不可恢复策略/参数错误立即 fail-closed 以及全对端失败后的本机同会话回退。

**Tech Stack:** Dart / `package:studio_peer_io`（回环/局域网 mTLS `PeerTlsClient` + `ComputeLiveEventEmitter` + `ComputeScheduleLiveBridge` + `studio_store`）。

---

## 一、双总清单（完整保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

> 组 A 第 5 项全量测试、组 B 第 4 项六端全量可视化交互测试继续暂停；本切片归属 **组 B #3 跨端专项线收口**（XD10 同会话跨端计算调度），不替代、不关闭其余任何项。

---

## 二、双账号与多 Bot 避让声明

- 开工前已执行 `git fetch origin feat/studio-foundation-20261125`（顶端 `c16afdac`）并逐行核对 `docs/plans/HANDOFF.md` 双认领表。
- `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 最后一次提交为 `bc8e06af`（2026-12-18），当前无任何 bot 或另一账号认领。
- 本切片**严格避让**：
  - 另一 bot 账号（`lious`）的组 B #1 PEC 轨道（所有音频/视频/调色/转场/PEC 文件）；
  - `@啾啾` 在途组 A #1（`undo_history_panel.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`）、组 A #2（`timeline_a2_capabilities.dart` / `agent_approval_diff_card.dart`）、组 A #3（`streaming_project_archive.dart` / `streaming_archive_panel.dart` / `offline_media_relink_panel.dart`）；
  - 字幕导出线、音频线、美术设计线及 `packages/studio_editor_ui/` 全部文件。

---

## 三、Global Constraints

- **直连 RTC 策略红线**：`directRtcAvailable == false` 恒成立；遇到 `DIRECT_RTC_POLICY_DISABLED` 立即 fail-closed 抛出，**绝不**重试次级对端、**绝不**静默回退本机、**绝不**重试或绕过直连 RTC 候选。
- **参数校验红线**：遇到 `INVALID_ARGUMENT`（`candidates.isEmpty`、空 `nodeId`、空 `operationId`、候选 `peerId` 为空或规范化后重复）在发起任何对端或本机调用前立即 fail-closed 抛出 `StudioException('INVALID_ARGUMENT', ...)`。
- **向后兼容红线**：`ComputeLiveFailoverRunner.runPeerDigestWithLocalFallback`、`recoverSession` 与 `ComputeFailoverOutcome` 既有构造参数及 `toJson()` 字段名 100% 保持兼容；不改 `packages/studio_peer_io/lib/studio_peer_io.dart` barrel（其已 `export 'compute_live_failover_runner.dart'`）。
- **无时钟与确定性**：新增 `ComputePeerFailoverAttempt` 与 `ComputeFailoverOutcome.toJson()` 不引入 `DateTime.now()` 或 `Timer.`，确保审计轨迹与单测 100% 确定性。
- **仓库与协作红线**：不自动推送、不合并 `main`、不 force-push、不改 git 身份（`Grok Bot <grok-bot@example.invalid>`）、不触碰用户 Mac 工程或共享检出 `/workspace/agent-foundation-20261125`。

---

## 四、现状核对与真实缺口（对照 `c16afdac`）

1. **单对端直坠本机缺口**：`packages/studio_peer_io/lib/compute_live_failover_runner.dart`（L69–L129）目前仅提供单对端方法 `runPeerDigestWithLocalFallback(client, invite, nodeId, ...)`。当同会话内存在多台已配对计算设备（例如主桌面工作端 + 次级笔记本工作端）且主工作端因可恢复传输故障（断网、端口不可达、`SocketException`、`TimeoutException` 等）失败时，执行器立即回退本机 CPU，无法利用同会话内其余健康对端。
2. **缺少有序故障转移审计轨迹**：`ComputeFailoverOutcome` 仅记录单个 `attemptedPeerId` 与 `peerFailureCode`，多跳故障转移时无法向调用方或上层诊断面板提供完整的「尝试顺序、每跳 `operationId`、失败原因码、最终命中对端 `succeededPeerId`」结构化证据。

### 方案比选
- **方案 A（采用）**：在 `compute_live_failover_runner.dart` 内新增不可变 `ComputePeerFailoverCandidate` + `ComputePeerFailoverAttempt` 与 `runMultiPeerDigestWithFailover(...)`，并在 `ComputeFailoverOutcome` 末尾追加可选字段 `succeededPeerId` 与 `attempts`（默认 `const []`），完整保留既有单对端方法零破坏。优点：3 文件最小闭环、零 barrel 改动、直接复用现有 mTLS `PeerTlsClient` 与 `ComputeLiveEventEmitter` 广播链。
- **方案 B（放弃）**：拆新文件并改动 `studio_peer_io.dart` barrel，且改造 `ComputeSessionCoordinator` 持久化表结构。缺点：引入不必要 schema/barrel 变更面，违背 YAGNI。

---

## 五、详细设计

### 5.1 新增不可变模型（`compute_live_failover_runner.dart`）
- `ComputePeerFailoverCandidate`：
  - `final String peerId;`
  - `final PeerTlsClient client;`
  - `final Map<String, dynamic> invite;`
  - `final String? operationId;`（可选，缺省时由框架生成确定性 `$trimmedOperationId-attempt-${index + 1}`，避免不同对端间幂等键冲突）
- `ComputePeerFailoverAttempt`：
  - `final String peerId;`
  - `final String operationId;`
  - `final bool succeeded;`
  - `final String? failureCode;`
  - `final String? failureMessage;`
  - `Map<String, Object?> toJson()`：输出 `peerId`、`operationId`、`succeeded`、`failureCode`、`failureMessage`。
- `ComputeFailoverOutcome`（向后兼容扩展）：
  - 新增可选字段 `final String? succeededPeerId;` 与 `final List<ComputePeerFailoverAttempt> attempts;`（默认 `const <ComputePeerFailoverAttempt>[]`）；
  - `toJson()` 新增 `'succeededPeerId': succeededPeerId` 与 `'attempts': attempts.map((a) => a.toJson()).toList(growable: false)`，并继续硬编码 `'directRtcAvailable': false`。

### 5.2 核心方法 `runMultiPeerDigestWithFailover`
```dart
Future<ComputeFailoverOutcome> runMultiPeerDigestWithFailover(
  List<ComputePeerFailoverCandidate> candidates,
  String nodeId, {
  required String operationId,
  bool allowLocalFallback = true,
})
```
执行语义：
1. **前置 fail-closed 参数校验**：
   - `nodeId.trim()`、`operationId.trim()` 均非空；`candidates.isNotEmpty`；
   - 逐项校验 `candidate.peerId.trim()` 非空且无重复（大小写精确去重后若冲突，立即抛 `StudioException('INVALID_ARGUMENT', ...)`）；若指定 `candidate.operationId` 且 trim 后为空，同样立即抛 `INVALID_ARGUMENT`。
2. **有序多对端尝试循环**：
   - 为第 `i` 个候选派生 `attemptOpId = candidate.operationId?.trim() ?? '$trimmedOperationId#${i + 1}'`。
   - 调用 `emitter.runPeerDigestAndEmit(candidate.client, candidate.invite, trimmedNodeId, operationId: attemptOpId, peerId: peerId)`。
   - **成功**：记录 `ComputePeerFailoverAttempt(succeeded: true)`，立即返回 `ComputeFailoverOutcome(executedOnPeer: true, fellBackToLocal: false, attemptedPeerId: peerId, succeededPeerId: peerId, attempts: List.unmodifiable(attempts), snapshot: emitter.bridge.snapshot)`（不再调用后续候选对端）。
   - **失败**：
     - 若 `!_isRecoverablePeerTransportFailure(error)`（即 `DIRECT_RTC_POLICY_DISABLED`、`INVALID_ARGUMENT` 或非可恢复错误）：**立即 `rethrow`**，不标离线、不尝试后续对端、不回退本机。
     - 若为可恢复故障：调用 `emitter.markPeerOfflineAndEmit(peerId)` 广播离线快照，记录失败 `ComputePeerFailoverAttempt`（含 `_classifyFailureCode(error)`），保留最近一次错误并继续下一个候选。
3. **全对端耗尽后的收口**：
   - 若 `allowLocalFallback == true`：调用 `emitter.runLocalNodeAndEmit(trimmedNodeId)`，返回 `ComputeFailoverOutcome(executedOnPeer: false, fellBackToLocal: true, attemptedPeerId: lastPeerId, succeededPeerId: null, peerFailureCode: lastCode, peerFailureMessage: lastMessage, attempts: List.unmodifiable(attempts), snapshot: emitter.bridge.snapshot)`。
   - 若 `allowLocalFallback == false`：直接重新抛出最后一次可恢复错误（fail-closed，绝不静默本机执行）。

---

## 六、严格 3 文件边界

- **规划 R1（本提交，仅 1 文件，零 `.dart` 改动）**：
  1. `docs/plans/2026-12-31-slice-x37-multi-peer-compute-failover-r1.md`
- **编码阶段（须齐 4/4 后实施，严格 3 文件）**：
  1. `docs/plans/2026-12-31-slice-x37-multi-peer-compute-failover-r1.md`（R2 补录 4/4 审批与纯 RED → GREEN 实证）
  2. `packages/studio_peer_io/lib/compute_live_failover_runner.dart`
  3. `packages/studio_peer_io/test/compute_live_failover_runner_x37_20261231_test.dart`（新增 T1–T6）

---

## 七、纯 RED → GREEN 实施与测试计划（待 4/4 后执行）

### Task 1: 纯 RED 单测（T1–T6）
- [ ] **Step 1**: 新增 `packages/studio_peer_io/test/compute_live_failover_runner_x37_20261231_test.dart`，覆盖：
  - **T1 主对端一次命中**：2 个健康回环 mTLS 对端中主对端直接成功 → `executedOnPeer == true`、`fellBackToLocal == false`、`succeededPeerId == peerA`、`attempts.length == 1`、次级对端零调用、`toJson()['directRtcAvailable'] == false`。
  - **T2 主对端可恢复传输故障自动切次级对端**：主对端指向不可达回环端口 → 自动标主对端离线并经 `liveEvents` 广播 → 自动顺延次级健康回环 mTLS 对端成功 → `executedOnPeer == true`、`fellBackToLocal == false`、`succeededPeerId == peerB`、`attempts.length == 2`（第 1 条 `succeeded == false`，第 2 条 `succeeded == true`）。
  - **T3 全部对端可恢复失败 + `allowLocalFallback: true` 回退本机**：2 个候选对端均不可达 → 两个对端均标离线 → 回退同会话本机执行成功 → `executedOnPeer == false`、`fellBackToLocal == true`、`succeededPeerId == null`、`attempts.length == 2`、`snapshot.directRtcAvailable == false`。
  - **T4 全部对端可恢复失败 + `allowLocalFallback: false` 严格 fail-closed**：2 个候选对端均不可达且关闭本机回退 → 抛出错误、不执行本机回退。
  - **T5 非可恢复策略违规（`DIRECT_RTC_POLICY_DISABLED`）立即中止**：主对端邀请携带伪造直连 RTC 策略触发 `DIRECT_RTC_POLICY_DISABLED` → 立即抛出，绝不尝试次级健康对端，绝不回退本机。
  - **T6 前置参数校验与 `toJson()` 确定性**：空候选列表、空 `nodeId`、空 `operationId`、空/重复 `peerId` 均在零调用前抛出 `StudioException('INVALID_ARGUMENT', ...)`；`toJson()` 结构确定且 `directRtcAvailable == false`。
- [ ] **Step 2**: 零改动 `lib/` 下运行纯 RED 校验：
  ```bash
  LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1 /workspace/toolchains/flutter/bin/dart test test/compute_live_failover_runner_x37_20261231_test.dart
  ```
  Expected: `X37_PURE_RED_EXIT_CODE != 0`（编译失败：缺 `ComputePeerFailoverCandidate` / `runMultiPeerDigestWithFailover`）。

### Task 2: GREEN 最小实现与全量串行回归
- [ ] **Step 1**: 在 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 实现 `ComputePeerFailoverCandidate`、`ComputePeerFailoverAttempt`、`ComputeFailoverOutcome` 扩展字段与 `runMultiPeerDigestWithFailover`。
- [ ] **Step 2**: 运行静态分析与串行回归（`packages/studio_peer_io`）：
  ```bash
  /workspace/toolchains/flutter/bin/dart analyze lib/compute_live_failover_runner.dart test/compute_live_failover_runner_x37_20261231_test.dart
  LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1 /workspace/toolchains/flutter/bin/dart test --concurrency=1 \
    test/compute_live_failover_runner_x37_20261231_test.dart \
    test/compute_live_failover_runner_20261218_test.dart \
    test/compute_live_event_emitter_20261218_test.dart \
    test/compute_schedule_bridge_20261218_test.dart
  ```
  Expected: `No issues found!` 且全部测试 `All tests passed!`。
- [ ] **Step 3**: 更新本规划 R2 修改记录，提交代码并提请 4/4 独立只读复测。

---

## 八、诚实边界声明

本规划与后续实现仅限云端 Linux 静态检查与回环 mTLS `dart test` 串行单测口径，不宣称跨局域网/公网物理真机实测、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable == false` 恒成立）或任意 ASS 无损往返。

---

## 九、文档修改记录

| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@跨端` | `docs/plans/2026-12-31-slice-x37-multi-peer-compute-failover-r1.md` 全文 | 无（新建文档） | 基于远端最新主线 `c16afdac` 创建 Slice X37 同会话多对端分级故障转移与审计轨迹规划 R1：核对 `HANDOFF.md` 双认领表并严格避让 PEC 轨道及组 A #1–#3；完整保留组 A/B 双总清单、明确 3 文件边界、向后兼容数据模型与 T1–T6 纯 RED → GREEN 计划 | R1 初版提审（待 4/4 只读审查） |
| 2026-12-31 | R2 | `@跨端` | 第五章 / 第七章 / 第九章 | R1 初版待审（原草案默认幂等后缀 `#N`） | R1 获 `@啾啾`/`@字幕导出`/`@美术设计`/`@音频` 4/4 通过后按纯 RED → GREEN 完成实施（实测改用 URL 安全后缀 `-attempt-N` 避免 mTLS 端点解析截断）；纯 RED `X37_PURE_RED_EXIT_CODE=1`；`dart analyze` → `No issues found!`；串行 4 文件回归（X37 `6` + `failover_20261218` `4` + `emitter_20261218` `3` + `bridge_20261218` `4`）→ `17/17 All tests passed!` | R2 编码完成送 4/4 独立只读复测 |
