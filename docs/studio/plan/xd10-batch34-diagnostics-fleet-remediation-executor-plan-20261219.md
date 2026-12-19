# XD10 Batch 34 纯文档规划：多端诊断车队处置执行器（`ComputeSessionDiagnosticsFleetRemediationExecutor`）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:verification-before-completion when implementing after 4/4 peer approval.

- **日期 / 基线**：2026-12-19 / `0f315f27`（已含 UI Batch 35 `78215121`、XD10 Batch 33 `85ed65d0`、PEC G36 `0f315f27`）
- **责任域**：跨端（`packages/studio_peer_ui/` 纯 Dart Web 安全独立子库，消费 Batch 31 `ComputeSessionDiagnosticsRemoteReceiver` 与 Batch 33 `ComputeSessionFleetRemediationPlan`，不改动既有 `compute_session_diagnostics_*` 实现与 barrel）
- **验证口径**：仅限云端 Linux 本机 Dart/Flutter 单测与静态门禁口径；不宣称 Web/macOS/Windows/iOS/Android 六端真机验收；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；`directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用）永久锁定。

---

## 1. 目标与背景
XD10 Batch 31 → 32 → 33 已依次落地：
- `ComputeSessionDiagnosticsRemoteReceiver`（多发送方单调防重放接收器，含 `evictSender`）；
- `ComputeSessionDiagnosticsFleetAggregator`（车队健康度与活性聚合）；
- `ComputeSessionDiagnosticsFleetRemediationPlanner`（无副作用、可哈希验真的处置规划 `ComputeSessionFleetRemediationPlan`）。

目前缺少把 `ComputeSessionFleetRemediationPlan` 中「可在本地内存安全执行的动作」落到 `ComputeSessionDiagnosticsRemoteReceiver` 并生成**可审计、幂等、SHA-256 防篡改执行报告**的桥接层：
- `quarantinePolicyViolator`（`POLICY_VIOLATION`）：必须 fail-closed 立即驱逐该发送方缓存（保留重放水位线防旧包回放）并登记不可静默解除的本地隔离名单 `quarantinedPeerIds`；
- `evictOrProbeStalePeer`（`PEER_STALE`）：默认保守模式不自动驱逐（返回 `deferred` 供上层探活），仅在显式 `allowAutoEvictStale: true` 时调用 `receiver.evictSender(peerId, clearReplayWatermark: false)`；
- `resyncPeerClock`（`CLOCK_SKEWED`）与 `rebuildReceiver`（`RECEIVER_CLOSED`）：本地无法伪造远端时钟校准或重建网络会话，诚实记录为 `advisoryOnly` / `requiresSessionRebuild`。

本批（XD10 Batch 34）新增纯 Dart Web 安全独立子库 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_executor.dart`，零网络 I/O、零系统时钟依赖、零触碰既有文件。

---

## 2. 方案对比

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（推荐）** | 新增纯 Dart Web 安全独立子库 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_executor.dart`，提供 `ComputeSessionDiagnosticsFleetRemediationExecutor` 与不可变 `ComputeSessionFleetRemediationExecutionReport`（含 canonical JSON + SHA-256 `reportDigest`） | 与 Batch 31/32/33 单一职责解耦、零改动既有文件与 barrel、幂等可审计、本地状态变更与无法本地完成的外置动作边界诚实清晰 | 新增 1 个子库与 1 份单测 | **采纳** |
| **方案 B** | 把执行逻辑直接写进 `ComputeSessionDiagnosticsRemoteReceiver`（Batch 31） | 少 1 个文件 | 破坏 Batch 31 接收器的单一职责并修改已合入稳定代码 | 拒绝 |
| **方案 C** | 在 `studio_peer_io/` 结合真实 socket/timer 自动重连与驱逐 | 看似贴近运行时 | 破坏纯 Dart Web 安全边界、引入 `dart:io`/`Timer.` 且无真机多端网络可验 | 拒绝 |

---

## 3. 详细设计与公开契约（方案 A）

### 3.1 目标文件
- 新增：`packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_executor.dart`
- 新增测试：`packages/studio_peer_ui/test/compute_session_diagnostics_fleet_remediation_executor_20261219_test.dart`
- 绝不改动：`packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、既有 `compute_session_diagnostics_*` 实现、`packages/studio_editor_ui/`、`packages/studio_peer_io/`、`studio_document/`、`studio_sdk/`、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 及冻结测试。

### 3.2 公开枚举与不可变模型
1. **`ComputeRemediationActionOutcome`**：
   - `applied`：已在本地 `ComputeSessionDiagnosticsRemoteReceiver` 执行（如隔离并驱逐违例节点，或在 `allowAutoEvictStale: true` 时驱逐过期节点）；
   - `skippedAlreadyApplied`：节点已处于本地隔离名单或已被驱逐，幂等跳过；
   - `deferred`：策略保守模式下暂缓自动驱逐（`PEER_STALE` 且 `allowAutoEvictStale == false`），保留给调用方探活确认；
   - `advisoryOnly`：仅建议项，本地无法直接修改远端节点时钟（`CLOCK_SKEWED`）；
   - `requiresSessionRebuild`：需要上层重建接收器实例，本地不能伪造恢复（`RECEIVER_CLOSED`）。
2. **`ComputeFleetRemediationExecutionRecord`**（`final class`）：
   - 字段：`actionKind`、`severity`、`reasonCode`、`targetPeerId`（`String?`）、`outcome`（`ComputeRemediationActionOutcome`）、`evictedFromReceiver`（`bool`）、`replayWatermarkPreserved`（`bool`）、`quarantined`（`bool`）
   - `toJson()`：固定键序输出。
3. **`ComputeSessionFleetRemediationExecutionReport`**（`final class`）：
   - `static const String schemaId = 'studio.computeSessionFleetRemediationExecutionReport.v1';`
   - 字段：`schemaVersion`、`sessionId`、`sourcePlanDigest`（绑定 `plan.planDigest`）、`sourceSummaryDigest`（绑定 `plan.sourceSummaryDigest`）、`executedAtMs`（显式注入的非负整型时间戳，零 `DateTime.now()`）、`allowAutoEvictStale`（`bool`）、`directRtcAvailable`（硬锁 `bool get directRtcAvailable => false;`）、`appliedCount`、`skippedCount`、`deferredCount`、`advisoryCount`、`requiresRebuildCount`、`quarantinedPeerIds`（按字典序升序的 `List<String>.unmodifiable`）、`records`（与输入 `plan.actions` 同序的 `List<ComputeFleetRemediationExecutionRecord>.unmodifiable`）、`reportDigest`（canonical JSON 体的 SHA-256 hex）
   - `toJson()`：包含全部规范字段 + `reportDigest`。

### 3.3 执行器行为与 fail-closed 护栏
`final class ComputeSessionDiagnosticsFleetRemediationExecutor`：
- 内部维护 `final Set<String> _quarantinedPeers = <String>{};`（通过 `List<String> get quarantinedPeerIds` 返回字典序只读快照）；
- `ComputeSessionFleetRemediationExecutionReport execute({required ComputeSessionFleetRemediationPlan plan, required ComputeSessionDiagnosticsRemoteReceiver receiver, required int executedAtMs, bool allowAutoEvictStale = false})`：
  1. **参数护栏（fail-closed）**：
     - `executedAtMs < 0` → 抛 `ArgumentError` 且不修改任何状态；
     - `plan.sessionId != receiver.sessionId` → 抛 `ArgumentError`（防跨会话误执行）且不修改任何状态；
  2. **逐动作执行（保持 `plan.actions` 既有确定性顺序）**：
     - `quarantinePolicyViolator`：若 `targetPeerId` 非空，总是保留重放水位线（`clearReplayWatermark: false`）调用 `receiver.evictSender(peerId)`；若此前已在 `_quarantinedPeers` 且本次未从 receiver 驱逐出新条目，记为 `skippedAlreadyApplied`（`quarantined: true`），否则登记入 `_quarantinedPeers` 并记为 `applied`；
     - `evictOrProbeStalePeer`：
       - 若 `targetPeerId` 已在 `_quarantinedPeers`（同节点违例与过期并存，前一条 `quarantinePolicyViolator` 已完成隔离与驱逐），记为 `skippedAlreadyApplied`（`quarantined: true`）；
       - 否则若 `!allowAutoEvictStale`，不触碰 receiver，记为 `deferred`；
       - 否则调用 `receiver.evictSender(peerId, clearReplayWatermark: false)`，按是否实际移除了缓存条目记为 `applied` 或 `skippedAlreadyApplied`；
     - `resyncPeerClock`：不修改 receiver，记为 `advisoryOnly`；
     - `rebuildReceiver`：不修改 receiver，记为 `requiresSessionRebuild`。
  3. **显式解除隔离接口**：`bool releaseQuarantine(String peerId)`（仅由上层显式调用，永不自动解除）。

---

## 4. 严格先红后绿 TDD 与验证计划

测试文件：`packages/studio_peer_ui/test/compute_session_diagnostics_fleet_remediation_executor_20261219_test.dart`

- **T1（空计划 / 健康计划 + 保守默认模式）**：
  - `idle` / `ready` 计划 → 0 条记录、计数全 0、`directRtcAvailable == false`、`quarantinedPeerIds` 为空；
  - 含 `PEER_STALE` + `CLOCK_SKEWED` + `RECEIVER_CLOSED` 计划在默认 `allowAutoEvictStale: false` 下执行 → 分别产出 `deferred` / `advisoryOnly` / `requiresSessionRebuild`，receiver 缓存原封不动。
- **T2（`allowAutoEvictStale: true` 驱逐与幂等性）**：
  - 开启 `allowAutoEvictStale: true` 执行 `PEER_STALE` → `applied`、`evictedFromReceiver == true`、`replayWatermarkPreserved == true`（验证 receiver 的 `latestBySender` 已移除该节点且 `replayWatermarks` 仍在）；
  - 再次执行同一计划 → `skippedAlreadyApplied`、`evictedFromReceiver == false`，零重复副作用。
- **T3（fail-closed 违例隔离与同节点次级过期去重）**：
  - 构造同时存在 `POLICY_VIOLATION` 与 `PEER_STALE` 的同节点计划；
  - 验证首条 `quarantinePolicyViolator` 记为 `applied`、节点进入 `quarantinedPeerIds` 且从 receiver 驱逐并保留重放水位线；次条 `evictOrProbeStalePeer` 记为 `skippedAlreadyApplied`（`quarantined: true`）；显式 `releaseQuarantine` 后方可解除。
- **T4（fail-closed 跨会话 / 负时间戳护栏 + SHA-256 `reportDigest` 验真）**：
  - `plan.sessionId != receiver.sessionId` 与 `executedAtMs < 0` 均抛 `ArgumentError` 且不污染 receiver 与 `_quarantinedPeers`；
  - `reportDigest` 为 64 位小写 hex 且与独立计算 `sha256(utf8.encode(jsonEncode(bodyWithoutDigest)))` 逐字节一致；`executedAtMs` 变化必然改变 `reportDigest`。
- **T5（静态门禁 + 分析 + 回归）**：
  - 静态门禁零命中 `dart:io`、`dart:ffi`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`、`DateTime.now`、`Timer.`；
  - `dart analyze` 新增 2 文件 `No issues found!`；
  - `flutter test --no-pub` 7 套件（Batch 34 + 33 + 32 + 31 + 30 + 29 + 25）全绿。

---

## 5. 边界与不变量（自审清单）
- [x] 纯文档规划阶段零代码、未推送、`remote.origin.pushurl = DISABLED`；
- [x] 严格纯 Dart Web 安全：零 `dart:io`、`dart:ffi`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`、`DateTime.now`、`Timer.`；
- [x] 零触碰 `studio_peer_ui.dart` barrel、既有 `compute_session_diagnostics_*` 实现、`packages/studio_editor_ui/`、字幕/音频/编辑器逆操作主路径、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- [x] 诚实声明仅限云端 Linux 本机 Dart/Flutter 单测口径，`directRtcAvailable == false` 永久锁定。

---

## 6. 修改记录
- **R1（2026-12-19 初稿自审）**：对照主线 `0f315f27` 核实 `ComputeSessionDiagnosticsRemoteReceiver.evictSender` 与 `ComputeSessionFleetRemediationPlan` 公开签名，明确同节点 `POLICY_VIOLATION` + `PEER_STALE` 并存时的去重语义（次条记 `skippedAlreadyApplied`）以及跨会话 / 负时间戳 fail-closed 护栏，零占位符，提交四方审阅。
- **R2（2026-12-19 编码与云端 Linux 本机实测记录）**：
  - 齐 4/4（啾啾 / 音频 / 字幕导出 / 美术设计）后在隔离工作区 `/workspace/studio-xd10-batch34-diagnostics-fleet-remediation-executor-code-20261219`（基线 `0f315f27`，`push=DISABLED`）严格先红后绿 TDD 实施；
  - 实测与既有 `ComputeSessionDiagnosticsRemoteReceiver.evictSender` 精确参数名对齐为 `preserveReplayWatermark: true`（语义与规划一致，保留重放水位线）；
  - **RED**：未新增 `compute_session_diagnostics_fleet_remediation_executor.dart` 前运行 T1–T4 触发 `CLEAN_RED_EXIT=1`；
  - **GREEN & 门禁（仅限云端 Linux 本机 Dart/Flutter 测试口径）**：T5 静态门禁 `T5_ZERO_HITS`；`dart analyze` 新增 2 个 `.dart` 文件 `No issues found!`；`flutter test --no-pub` 7 套件（Batch 34 + 33 + 32 + 31 + 30 + 29 + 25）32/32 全绿；`directRtcAvailable == false` 硬锁不变。
