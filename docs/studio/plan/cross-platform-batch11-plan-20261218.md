# Cross-Platform Batch 11 Implementation Plan: Same-Session Compute Failover & Recovery Runner (`studio_peer_io`)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:test-driven-development` and `superpowers:verification-before-completion` when implementing after 4/4 design review approval. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在 `packages/studio_peer_io/` 中新增专注的 `ComputeLiveFailoverRunner` 与 `ComputeFailoverOutcome`，为同会话跨端计算补齐「对端传输故障自动标记离线 + 同会话本地回退执行并广播实时快照」以及「崩溃重启后 `ComputeSessionCoordinator.recover(...)` 重绑 `ComputeScheduleLiveBridge` / `ComputeLiveEventEmitter` 并推送恢复快照」两条真实运行闭环。

**Architecture:** 采用独立组合层（方案 A），新增 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 组合既有 `ComputeScheduleLiveBridge` 与 `ComputeLiveEventEmitter`，零修改 `compute_session.dart` TLS 线协议、`compute_schedule_bridge.dart` 与 `compute_live_event_emitter.dart`。严格区分可回退的对端传输/断开故障与不可回退的策略/参数错误（如 `DIRECT_RTC_POLICY_DISABLED`、`INVALID_ARGUMENT`），后者始终 fail-closed 抛出不静默吞错。

**Tech Stack:** Dart (`packages/studio_peer_io`, `dart:io`, `dart:async`, `package:studio_store/studio_store.dart`), `dart test` / `dart analyze`（仅云端 Linux 本地 loopback/TLS 验证）。

## Global Constraints

- 严格限定 `packages/studio_peer_io/`：零 `package:flutter/`、零 `studio_peer_ui` 或 `studio_editor_ui` 循环依赖。
- 零修改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/`、冻结测试，以及音频/字幕/UI/C++ 任何文件。
- 直接 RTC 策略不变式不可破坏：`directRtcAvailable == false`，绝不重试、伪造或绕过直接 RTC 候选；遇到 `DIRECT_RTC_POLICY_DISABLED` 必须原样 fail-closed 抛出，禁止触发本地回退掩盖策略违规。
- 严格诚实口径：本批次仅在云端 Linux loopback/TLS 环境验证，绝不宣称 macOS/Windows/iOS/Android/Web 六端或真机验收完成；`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`，预览与导出整体仍未完全一致。
- 工作流门禁：本提交仅包含纯文档规划，零产品代码；须自审并获四家（啾啾、音频、字幕导出、美术设计）全部审核通过后，再另起编码提交按 TDD 先红后绿实现。

---

## 方案对比与选型（Brainstorming）

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立 `packages/studio_peer_io/lib/compute_live_failover_runner.dart`（`ComputeLiveFailoverRunner` + `ComputeFailoverOutcome`），仅在 `lib/studio_peer_io.dart` 追加 1 行导出 | 职责单一、与既有 `ComputeScheduleLiveBridge` / `ComputeLiveEventEmitter` 零侵入解耦、单测隔离清晰 | 新增 1 个小文件与 1 个导出符号 | **推荐采用** |
| **方案 B（放弃）** | 直接把故障回退与会话恢复逻辑写入 `ComputeLiveEventEmitter` 与 `ComputeScheduleLiveBridge` | 无需新增文件 | 混合「事件广播」与「容错重试/磁盘恢复」两种职责，增大既有类回归面 | 不采用 |

---

## 接口与文件结构

**编码阶段仅触碰以下 3 个文件（均在 `packages/studio_peer_io/` 内）：**

1. **Create:** `packages/studio_peer_io/lib/compute_live_failover_runner.dart`
   - `final class ComputeFailoverOutcome`
     - 字段：`nodeId`（`String`）、`digest`（`String`）、`executedOnPeer`（`bool`）、`fellBackToLocal`（`bool`）、`attemptedPeerId`（`String?`）、`peerFailureCode`（`String?`）、`peerFailureMessage`（`String?`）、`snapshot`（`ComputeLiveScheduleSnapshot`）。
     - `Map<String, Object?> toJson()`：稳定确定性 JSON，包含 `directRtcAvailable: false`、`verifiedOnLinuxLoopbackOnly` 不虚报。
   - `final class ComputeLiveFailoverRunner`
     - 构造：`ComputeLiveFailoverRunner(this.emitter)`（复用已有 `ComputeLiveEventEmitter`）。
     - `Future<ComputeFailoverOutcome> runPeerDigestWithLocalFallback(PeerTlsClient client, Map<String, dynamic> invite, String nodeId, {required String operationId, String? peerId, bool allowLocalFallback = true})`：
       1. 参数校验：`nodeId.trim().isEmpty` 或 `operationId.trim().isEmpty` 直接抛 `StudioException('INVALID_ARGUMENT', ...)`。
       2. 优先调用 `emitter.runPeerDigestAndEmit(client, invite, nodeId, operationId: operationId, peerId: peerId)`；成功时返回 `ComputeFailoverOutcome(executedOnPeer: true, fellBackToLocal: false, digest: ..., snapshot: emitter.bridge.snapshot)`。
       3. 捕获异常时先执行 `_isRecoverablePeerTransportFailure(error)`：
          - 若 `error is StudioException` 且 `error.code == 'DIRECT_RTC_POLICY_DISABLED'` 或 `error.code == 'INVALID_ARGUMENT'`：直接 `rethrow`（绝不吞错、绝不回退）。
          - 若 `!allowLocalFallback`：直接 `rethrow`。
          - 若属于可回退的对端传输/断开/超时/对端不可用故障（`SocketException`、`HandshakeException`、`TlsException`、`TimeoutException`、`HttpException`、`IOException`，或其他对端执行期 `StudioException`）：
            - 若 `peerId != null && peerId.trim().isNotEmpty`：调用 `emitter.markPeerOfflineAndEmit(peerId.trim())`；
            - 调用 `emitter.runLocalNodeAndEmit(nodeId)` 在同一会话内完成本地回退计算并广播最新快照；
            - 返回 `ComputeFailoverOutcome(executedOnPeer: false, fellBackToLocal: true, attemptedPeerId: ..., peerFailureCode: ..., peerFailureMessage: ..., digest: localDigest, snapshot: emitter.bridge.snapshot)`。
          - 其他未识别编程错误（如 `ArgumentError`、`StateError`）直接 `rethrow`。
     - `static Future<ComputeLiveFailoverRunner> recoverSession(Directory root, String projectId, {required String sessionId, required String planHash, required String ownerFingerprint, String localRole = 'host', List<Map<String, Object?>> peerCapabilityAdvertisements = const []})`：
       1. 调用 `ComputeSessionCoordinator.recover(root, projectId, sessionId: sessionId, planHash: planHash, ownerFingerprint: ownerFingerprint)` 恢复会话；
       2. 构建 `ComputeScheduleLiveBridge(coordinator: recovered, localRole: localRole)` 与 `ComputeLiveEventEmitter(bridge)`；
       3. 逐条通过 `bridge.ingestPeerCapabilityAdvertisement(adv)` 注入已验证能力（若含伪造 `directRtcAvailable: true`，自动由既有桥接抛 `DIRECT_RTC_POLICY_DISABLED` 并在失败前关闭已恢复协调器防资源泄漏）；
       4. 调用 `emitter.emitCurrentSnapshot()` 广播恢复后的实时快照并返回 `ComputeLiveFailoverRunner(emitter)`。
2. **Modify:** `packages/studio_peer_io/lib/studio_peer_io.dart`
   - 新增 1 行：`export 'compute_live_failover_runner.dart';`
3. **Create:** `packages/studio_peer_io/test/compute_live_failover_runner_20261218_test.dart`

---

## TDD 实施步骤（待 4/4 审过后再执行）

### Task 1: 对端传输故障同会话自动回退本地 + 广播流快照更新

- [ ] **Step 1: 编写失败测试（Red）**
  - 测试 1：真实 loopback TLS 对端正常在线时，`runPeerDigestWithLocalFallback` 在对端完成节点，返回 `executedOnPeer == true`、`fellBackToLocal == false`，`liveEvents` 收到 `completedJobs == 1` 且 `directRtcAvailable == false`。
  - 测试 2：对端 TLS 服务已关闭（触发真实 `SocketException` 连接拒绝）时，`runPeerDigestWithLocalFallback` 自动标记该 `peerId` 离线、在同一会话内通过 `runLocalNodeAndEmit` 完成该节点，返回 `executedOnPeer == false`、`fellBackToLocal == true`、`peerFailureCode == 'PEER_TRANSPORT_FAILURE'`、`digest` 非空且与本地结果一致，`liveEvents` 依次收到对端离线快照与本地完成快照（`executionMode == 'localFallback'`、`completedJobs == 1`）。
  - 测试 3：`allowLocalFallback: false` 或非法空 `nodeId` / `operationId` 时严格 fail-closed 抛出，不触发本地执行。
- [ ] **Step 2: 运行测试确认先红**
  - Run: `cd packages/studio_peer_io && PATH="/workspace/toolchains/flutter/bin:$PATH" dart test test/compute_live_failover_runner_20261218_test.dart`
  - Expected: FAIL（`compute_live_failover_runner.dart` 尚不存在）
- [ ] **Step 3: 最小实现并导出**
  - 创建 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 并在 `packages/studio_peer_io/lib/studio_peer_io.dart` 追加导出。
- [ ] **Step 4: 运行测试确认变绿（Green）**
  - Run: `cd packages/studio_peer_io && PATH="/workspace/toolchains/flutter/bin:$PATH" dart test test/compute_live_failover_runner_20261218_test.dart`
  - Expected: PASS

### Task 2: 会话崩溃恢复重绑广播流 + `DIRECT_RTC_POLICY_DISABLED` 不可回退守护

- [ ] **Step 1: 编写失败测试（Red）**
  - 测试 4：使用 `enableRecovery(ownerFingerprint)` 完成前置节点并关闭原协调器后，调用 `ComputeLiveFailoverRunner.recoverSession(...)` 成功恢复会话、`bridge.snapshot` 保留已提交节点状态，且 `recoverSession` 若收到伪造 `directRtcAvailable: true` 能力通告时直接抛 `StudioException('DIRECT_RTC_POLICY_DISABLED', ...)` 并清理已恢复资源。
  - 测试 5：校验 `ComputeFailoverOutcome.toJson()` 字段稳定性与 `directRtcAvailable == false` 不变式。
- [ ] **Step 2: 补齐实现并联合回归**
  - Run:
    ```bash
    cd packages/studio_peer_io
    PATH="/workspace/toolchains/flutter/bin:$PATH" dart analyze \
      lib/compute_live_failover_runner.dart \
      lib/studio_peer_io.dart \
      test/compute_live_failover_runner_20261218_test.dart
    PATH="/workspace/toolchains/flutter/bin:$PATH" dart test \
      test/compute_live_failover_runner_20261218_test.dart \
      test/compute_live_event_emitter_20261218_test.dart \
      test/compute_schedule_bridge_20261218_test.dart
    ```
  - Expected: `dart analyze` 0 issues，全部测试通过（仅限云端 Linux loopback/TLS 本地验证）。

---

## 自审清单（Self-Review）

1. **占位符检查**：无 `TBD`/`TODO`、无模糊错误处理描述，所有类名、方法签名、文件路径与命令均精确落地。
2. **策略与边界检查**：严格限定 `packages/studio_peer_io/` 纯 Dart+`dart:io` 层；零 `package:flutter/` 与 UI 循环依赖；`DIRECT_RTC_POLICY_DISABLED` 与 `INVALID_ARGUMENT` 明确禁止回退；零触碰 schema v9、音频、字幕、UI、C++。
3. **诚实口径检查**：明确仅限云端 Linux loopback/TLS 本地验证，不宣称六端/真机验收通过，`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`。
4. **范围检查**：单一内聚切片（failover + recovery runner），可直接承接已 4/4 过审的 Batch 10（`ComputeLiveStreamConsumer`）与已合入的 UI Batch 6 Slice 3（`computeLiveEvents` 自动刷新钩子）。

## 修改记录

| 日期 | 文件 | 改动摘要 | 原因 | 状态 |
| --- | --- | --- | --- | --- |
| 2026-12-18 | `docs/studio/plan/cross-platform-batch11-plan-20261218.md` | 新增跨端 Batch 11 纯文档规划（`ComputeLiveFailoverRunner` 同会话对端故障自动回退本地 + 会话崩溃恢复重绑广播流），含方案对比、精确接口、TDD 步骤与自审清单 | Batch 10（`f1625d59`）已 4/4 过审且 UI Batch 6 Slice 3（`05deb650`）已合入，补齐 `studio_peer_io` 同会话故障自动回退与恢复广播闭环，零产品代码，送四家互审 | 已自审，待四家互审 |
