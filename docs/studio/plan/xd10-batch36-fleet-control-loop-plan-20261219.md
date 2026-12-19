# XD10 Batch 36 纯文档规划：`ComputeSessionFleetControlLoop`（多设备诊断—规划—执行—协调器闭环编排器，R2）

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:test-driven-development` and `superpowers:verification-before-completion` when implementing after 4/4 peer approval.

- **基线提交**：`ef7191bd`（`feat/studio-foundation-20261125`，已含 Batch 30–35 全链路与 UI Batch 37）
- **规划分支 / 工作区**：`xd10/batch36-fleet-control-loop-plan-20261219`（`/workspace/studio-xd10-batch36-fleet-control-loop-plan-20261219`，`push=DISABLED`）
- **目标产物**：纯 Dart、Web 安全、零计时器、零 UI 依赖的端到端编排器 `ComputeSessionFleetControlLoop` 及不可变周期快照 `ComputeSessionFleetControlLoopSnapshot`
- **诚实口径**：仅限云端 Linux 本机纯 Dart 单测口径；不宣称 Web/macOS/Windows/Linux/iOS/Android 六端真机完成，`directRtcAvailable` 永久锁定 `false`，不宣称预览与导出整体一致。

---

## 1. 背景与目标

**Goal:** 在 `packages/studio_peer_ui/lib/compute_session_fleet_control_loop.dart` 中提供单一、确定性、纯 Dart 的端到端编排器 `ComputeSessionFleetControlLoop`，将 Batch 31（`ComputeSessionDiagnosticsRemoteReceiver`）→ Batch 32（`ComputeSessionDiagnosticsFleetAggregator`）→ Batch 33（`ComputeSessionDiagnosticsFleetRemediationPlanner`）→ Batch 34（`ComputeSessionDiagnosticsFleetRemediationExecutor`）→ Batch 35（`ComputeSessionFleetRemediationCoordinatorBridge`）收口为可组合、可观测、零隐式后台轮询的闭环控制面，并向宿主（`apps/studio_demo` / `studio_editor_ui`）产出单一不可变 `ComputeSessionFleetControlLoopSnapshot`。

**Architecture:** 仅组合既有 Batch 30–35 公开类与 `ComputeSessionCoordinator`，不修改任何既有文件与 barrel；所有时间（`evaluatedAtMs`）与关键控制动作（`runCycle`、`releaseQuarantine`、`closeReceiver`、`rebuildReceiver`）均由调用方显式触发，不引入 `Timer` 或 `DateTime.now()`，确保跨平台确定性回放与 SHA-256 摘要链可验证。

**Tech Stack:** Pure Dart (`dart:convert`), `package:crypto/crypto.dart`, `packages/studio_peer_ui` 既有纯 Dart 子库。

---

## 2. 全局硬约束（Global Constraints）

1. **纯 Dart & Web 安全**：禁止导入 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`；禁止 `DateTime.now()` 与 `Timer.`。
2. **三大永久诚实锁**：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false` 必须作为硬编码不可变 getter 与规范 JSON 摘要字段，禁止通过构造参数覆盖。
3. **零既有文件改动**：不改 `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel，不改 Batch 30–35 既有实现、`ComputeSessionCoordinator`、`packages/studio_editor_ui/`、`studio_document/`、`studio_sdk/`、schema v9、`LICENSE.core`、`docs/implementation/` 与任何冻结测试。
4. **禁止自动重建接收器**：当接收器已关闭（`receiver.state.isClosed == true`）时，`runCycle` 必须诚实产出 `receiverClosed: true`、`executionReport.requiresRebuildCount > 0`、`coordinatorSyncReport.sessionRebuildRequired == true`，**绝不**在 `runCycle` 内隐式重建接收器；仅在显式 `await rebuildReceiver()` 时关闭旧接收器、创建新接收器并递增 `receiverGeneration`。
5. **隔离跨重建持久性**：显式 `await rebuildReceiver()` 更换 `ComputeSessionDiagnosticsRemoteReceiver` 时，必须保留 `ComputeSessionDiagnosticsFleetRemediationExecutor` 中的已隔离节点集合（`quarantinedPeerIds`）与 `ComputeSessionCoordinator` 会话状态，防止策略违规节点借接收器重建绕过隔离重新入网。

---

## 3. 方案对比

| 方案 | 做法 | 优点 | 缺点 / 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）** | 新增独立子库 `compute_session_fleet_control_loop.dart`，纯组合 Batch 31–35 公开 API，显式方法驱动（`ingestRemoteWireMap` / `ingestRemoteWireJson` / `ingestPeerAdvertisement` / `runCycle` / `releaseQuarantine` / `closeReceiver` / `rebuildReceiver`），产出不可变 `ComputeSessionFleetControlLoopSnapshot` 与 `loopDigest` | 零侵入既有代码与 barrel；完全确定性、无计时器；单一快照可直接供 UI Batch 38+ 与 Demo 消费；隔离在 `rebuildReceiver()` 后依然有效 | 多一个独立编排子库（职责单一清晰，完全可接受）→ **采用方案 A** |
| **方案 B** | 将远程诊断接收、聚合、规划、执行与桥接直接合入 `ComputeSessionCoordinator` | 少一个文件 | 严重膨胀核心调度器、破坏分层边界、牵连既有协调器调用方与单测 → **否决** |
| **方案 C** | 在 `studio_peer_io` 或 `studio_editor_ui` 引入 `Timer.periodic` 后台轮询控制器 | 调用方免手调 `runCycle` | 违反纯 Dart / 零 `Timer` / 零 `DateTime.now()` 约束；非确定性且容易掩盖 `sessionRebuildRequired` 人工确认门 → **否决** |

---

## 4. 文件清单与公开契约（逐项对齐 `ef7191bd` 真实源码）

### 4.1 文件清单（编码阶段仅新增 2 文件 + 更新本计划 R3 实证）
- Create: `packages/studio_peer_ui/lib/compute_session_fleet_control_loop.dart`
- Create: `packages/studio_peer_ui/test/compute_session_fleet_control_loop_20261219_test.dart`
- Modify: `docs/studio/plan/xd10-batch36-fleet-control-loop-plan-20261219.md`（仅追加编码与测试实证）

### 4.2 公开类型与方法契约

1. `ComputeSessionFleetControlLoopSnapshot`（不可变值对象）：
   - `static const String schemaId = 'xd10.fleet_control_loop.v1';`
   - `final String sessionId;`
   - `final int cycleSequence;`（从 1 起单调递增）
   - `final int receiverGeneration;`（从 1 起，仅 `rebuildReceiver()` 递增）
   - `final int evaluatedAtMs;`
   - `final bool receiverClosed;`
   - `final ComputeSessionDiagnosticsFleetSummary summary;`
   - `final ComputeSessionFleetRemediationPlan remediationPlan;`
   - `final ComputeSessionFleetRemediationExecutionReport executionReport;`
   - `final ComputeSessionFleetCoordinatorSyncReport coordinatorSyncReport;`
   - `final ComputeSessionSnapshot coordinatorSnapshot;`
   - `final List<String> quarantinedPeerIds;`（不可变、字典序）
   - `final String loopDigest;`（SHA-256 hex，覆盖 canonical JSON 含 4 阶段子摘要 `summaryDigest`/`planDigest`/`reportDigest`/`syncDigest`、`cycleSequence`、`receiverGeneration`、`evaluatedAtMs`、`receiverClosed`、`quarantinedPeerIds` 及 3 项诚实锁）
   - `bool get directRtcAvailable => false;`
   - `bool get sixPlatformVerified => false;`
   - `bool get previewExportConsistent => false;`
   - `Map<String, Object?> toJson()`

2. `ComputeSessionFleetControlLoop`（有状态编排器，零计时器）：
   - **构造**（仅注入有实例或策略配置的组件；`ComputeSessionDiagnosticsFleetAggregator` 与 `ComputeSessionFleetRemediationCoordinatorBridge` 均为静态方法类，不设无效构造参数）：
     ```dart
     ComputeSessionFleetControlLoop({
       required ComputeSessionCoordinator coordinator,
       ComputeSessionDiagnosticsRemoteReceiver? receiver,
       ComputeSessionDiagnosticsFleetRemediationPlanner? planner,
       ComputeSessionDiagnosticsFleetRemediationExecutor? executor,
     })
     ```
     - 若传入 `receiver` 且 `receiver.state.sessionId != coordinator.sessionId`，立即抛出 `ArgumentError`（零副作用）。
     - 未传 `receiver` 时自动创建 `ComputeSessionDiagnosticsRemoteReceiver(sessionId: coordinator.sessionId)`；未传 `planner` 使用 `const ComputeSessionDiagnosticsFleetRemediationPlanner()`；未传 `executor` 使用 `ComputeSessionDiagnosticsFleetRemediationExecutor()`。
   - **只读属性**：
     - `String get sessionId`
     - `int get cycleSequence`（初始 0）
     - `int get receiverGeneration`（初始 1）
     - `bool get isReceiverClosed => _receiver.state.isClosed;`
     - `List<String> get quarantinedPeerIds`（不可变字典序，透传 `_executor.quarantinedPeerIds`）
     - `ComputeSessionFleetControlLoopSnapshot? get lastSnapshot`（初始 `null`）
     - `bool get directRtcAvailable => false`
     - `bool get sixPlatformVerified => false`
     - `bool get previewExportConsistent => false`
   - **公开方法**：
     - `ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireMap(Map<String, Object?> raw)`：透传当前 `_receiver.ingestWireMap(raw)`；接收器已关闭时由 `_receiver` fail-closed 返回拒绝结果（`receiverClosedErrorCode`），不自动重建。
     - `ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireJson(String wireJson)`：先检查 `isReceiverClosed`（已关闭直接返回 `_receiver.ingestWireMap(const <String, Object?>{})` 保持一致错误码），否则 `jsonDecode(wireJson)`；若 JSON 非法或根节点非 `Map<String, Object?>`，fail-closed 返回 `ComputeSessionDiagnosticsWireDecodeResult.rejected(errorCode: 'INVALID_WIRE_JSON', reason: ...)`，绝不抛未捕获异常；合法 Map 转发给 `ingestRemoteWireMap`。
     - `ComputeGuardedAdvertisementResult ingestPeerAdvertisement({required Map<String, Object?> advertisement, required bool online, required bool acceptsRemoteJobs, int maxConcurrentJobs = 1})`：透传静态方法 `ComputeSessionFleetRemediationCoordinatorBridge.ingestPeerAdvertisementGuarded(coordinator: _coordinator, executor: _executor, advertisement: advertisement, online: online, acceptsRemoteJobs: acceptsRemoteJobs, maxConcurrentJobs: maxConcurrentJobs)`。
     - `ComputeSessionFleetControlLoopSnapshot runCycle({required int evaluatedAtMs, int staleAfterMs = ComputeSessionDiagnosticsFleetAggregator.defaultStaleAfterMs, int maxFutureSkewMs = ComputeSessionDiagnosticsFleetAggregator.defaultMaxFutureSkewMs, bool allowAutoEvictStale = false})`：
       - 前置校验 `evaluatedAtMs < 0`、`staleAfterMs < 0`、`maxFutureSkewMs < 0`，任一非法即抛 `ArgumentError`，`cycleSequence` 与 `lastSnapshot` 零变动；
       - 依次调用：
         1. `ComputeSessionDiagnosticsFleetAggregator.aggregate(_receiver.state, nowMs: evaluatedAtMs, staleAfterMs: staleAfterMs, maxFutureSkewMs: maxFutureSkewMs)`
         2. `_planner.plan(summary)`
         3. `_executor.execute(plan: remediationPlan, receiver: _receiver, executedAtMs: evaluatedAtMs, allowAutoEvictStale: allowAutoEvictStale)`
         4. `ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(coordinator: _coordinator, report: executionReport, syncedAtMs: evaluatedAtMs)`
       - 递增 `_cycleSequence`，组装不可变 `ComputeSessionFleetControlLoopSnapshot` 并更新 `_lastSnapshot` 后返回。
     - `bool releaseQuarantine(String peerId)`：透传 `_executor.releaseQuarantine(peerId)`。
     - `Future<void> closeReceiver() => _receiver.close();`（显式异步幂等关闭当前接收器）。
     - `Future<int> rebuildReceiver() async`：显式异步重建接收器——先 `await _receiver.close()`，再新建 `ComputeSessionDiagnosticsRemoteReceiver(sessionId: sessionId)`，递增 `_receiverGeneration` 并返回新代次；**保留** `_coordinator` 与 `_executor` 隔离清单不变。

---

## 5. 自审与同行评审修订记录

### 5.1 R1 自审记录（初稿送审前）
1. **R1-1**：明确 `rebuildReceiver()` 仅替换 `_receiver`、保留 `_executor` 隔离清单，防止策略违规节点跨重建逃逸。
2. **R1-2**：前置校验 `runCycle` 负时间/负阈值参数，异常路径零副作用。
3. **R1-3**：允许相同 `evaluatedAtMs` 幂等复跑 `runCycle`，`cycleSequence` 单调递增并纳入 `loopDigest`。
4. **R1-4**：构造期校验 `receiver.state.sessionId == coordinator.sessionId`，跨会话即抛 `ArgumentError`。

### 5.2 R2 修订记录（响应 @啾啾 5 项精确契约核对 + @美术设计/@音频/@字幕导出 符号对齐建议）
1. **对齐 Batch 32/35 类名与字段名**：`summary` 类型修正为 `ComputeSessionDiagnosticsFleetSummary`，`coordinatorSyncReport` 类型修正为 `ComputeSessionFleetCoordinatorSyncReport`，会话重建字段修正为 `sessionRebuildRequired`。
2. **对齐 Batch 31 接收器入站契约**：明确直接提供 `ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireMap(Map<String, Object?> raw)` 透传 `_receiver.ingestWireMap(raw)`，并明确 `ingestRemoteWireJson(String wireJson)` 在编排器内做 `jsonDecode` + `INVALID_WIRE_JSON` fail-closed 拒绝，返回真实类型 `ComputeSessionDiagnosticsWireDecodeResult`。
3. **对齐 Batch 31 异步关闭与状态读取**：`isReceiverClosed` 改为读取 `_receiver.state.isClosed`，`closeReceiver()` 修正为 `Future<void>`、`rebuildReceiver()` 修正为 `Future<int>`，先 `await _receiver.close()` 再重建，杜绝 `unawaited` 泄漏。
4. **对齐 Batch 35 隔离守卫签名**：`ingestPeerAdvertisement` 返回类型修正为 `ComputeGuardedAdvertisementResult`，参数对齐 `ComputeSessionFleetRemediationCoordinatorBridge.ingestPeerAdvertisementGuarded` 的 `advertisement`、`online`、`acceptsRemoteJobs`、`maxConcurrentJobs`。
5. **移除静态工具类无效构造注入**：移除构造函数中无效的 `aggregator` 与 `bridge` 参数，仅保留有实例状态或策略配置的 `coordinator`、`receiver`、`planner`、`executor`；同时 `runCycle` 参数名与默认值对齐 Batch 32/34 实码（`staleAfterMs = defaultStaleAfterMs`、`maxFutureSkewMs = defaultMaxFutureSkewMs`、`allowAutoEvictStale = false`，移除 Batch 34 中不存在的 `preserveReplayWatermarkOnEvict` 参数）。

---

## 6. TDD 任务拆解（T1–T5）

- **T1（端到端健康 + 策略违规隔离 + 过期驱逐闭环）**：
  - 通过 `ingestPeerAdvertisement` 注册 `peer-b`（违规）、`peer-c`（过期）、`peer-z`（健康），提交任务覆盖运行中/排队/已完成终态；经 `ingestRemoteWireJson` / `ingestRemoteWireMap` 注入三节点远端诊断信封；以 `allowAutoEvictStale: true` 运行 `runCycle`。
  - 断言单次 `runCycle` 产出完整 `ComputeSessionFleetControlLoopSnapshot`：`cycleSequence == 1`、`receiverGeneration == 1`、`peer-b` 被隔离且下线、`peer-c` 被驱逐且下线、活跃任务重平衡至 `peer-z` / `localFallback`、已完成任务历史保留、`loopDigest` 与 4 阶段摘要严格对齐，三大诚实锁永久为 `false`。
- **T2（保守默认与幂等重复周期 + 非法 JSON fail-closed）**：
  - 默认 `allowAutoEvictStale: false` 下过期节点仅 `deferredByPolicy` 不被驱逐也不触发协调器下线；同一 `evaluatedAtMs` 重复 `runCycle` 不重复产生破坏性副作用，`cycleSequence` 递增为 2，且 `toJson()` 可完整序列化；向 `ingestRemoteWireJson` 传入损坏 JSON 或非对象 JSON 时返回 `INVALID_WIRE_JSON` 拒绝结果且不抛异常。
- **T3（接收器异步关闭 fail-closed + 显式 `await rebuildReceiver()` + 跨重建隔离持久性）**：
  - 隔离 `peer-b` 后执行 `await closeReceiver()`；再次 `runCycle()` 诚实产出 `receiverClosed == true`、`executionReport.requiresRebuildCount > 0`、`coordinatorSyncReport.sessionRebuildRequired == true`，且 `receiverGeneration` 保持 `1`（不自动重建），`ingestRemoteWireMap` / `ingestRemoteWireJson` 均返回关闭拒绝结果。
  - 显式 `await rebuildReceiver()` 后 `receiverGeneration == 2`、`isReceiverClosed == false`、新信封可正常入站；**同时 `peer-b` 仍在 `quarantinedPeerIds` 中，其 `online: true` 广播仍被 `ingestPeerAdvertisement` fail-closed 拦截**，直至显式 `releaseQuarantine('peer-b')` 后才允许重新入网。
- **T4（失败关闭参数守卫与确定性 `loopDigest`）**：
  - 构造期跨会话 `receiver` 抛 `ArgumentError`；`runCycle` 负 `evaluatedAtMs` / 负 `staleAfterMs` / 负 `maxFutureSkewMs` 抛 `ArgumentError` 且 `cycleSequence`、`lastSnapshot` 零变动；校验 `loopDigest` 精确匹配 canonical JSON 的 SHA-256 十六进制摘要。
- **T5（静态门禁与回归）**：
  - 正则门禁零命中（`dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.` → `T5_ZERO_HITS`）；
  - `dart analyze` 新增 2 份 `.dart` 文件 0 issues；
  - `flutter test --no-pub` 覆盖 Batch 36 + Batch 35/34/33/32/31/30/25 + `compute_session_coordinator` 9 套件全绿。

### 5.3 R3 编码与本地验证实证（2026-12-19，云端 Linux 纯 Dart 单测口径）
1. **实码两处细化对齐 `ef7191bd`**：
   - `ComputeSessionFleetControlLoopSnapshot` 的协调器诊断快照字段对齐为 `final ComputeSessionDiagnosticsSnapshot coordinatorDiagnosticsSnapshot;`（通过 `ComputeSessionDiagnosticsAdapter.project(coordinator: _coordinator, telemetry: ComputeSessionTelemetryInputs(snapshotAtMs: evaluatedAtMs))` 投影）；
   - `ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport` 的时间戳具名参数对齐实码 `appliedAtMs: evaluatedAtMs`。
2. **严格 RED → GREEN**：
   - 先新增 `packages/studio_peer_ui/test/compute_session_fleet_control_loop_20261219_test.dart`（T1–T4），在未创建实现文件前运行 `flutter test --no-pub` 实证 `CLEAN_RED_EXIT=1`；
   - 新增 `packages/studio_peer_ui/lib/compute_session_fleet_control_loop.dart` 后全绿通过。
3. **静态门禁、分析与 9 套件回归**：
   - T5 静态门禁（`dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`）→ **`T5_ZERO_HITS`**；
   - `dart analyze` 新增 2 份 `.dart` 文件 → **`No issues found!`**；
   - `flutter test --no-pub` 9 套件（Batch 36 + Batch 35/34/33/32/31/30/25 + `compute_session_coordinator`）→ **`40/40 All tests passed!`**。
4. **边界确认**：仅包含 3 份新增文件（`compute_session_fleet_control_loop.dart`、`compute_session_fleet_control_loop_20261219_test.dart`、`docs/studio/plan/xd10-batch36-fleet-control-loop-plan-20261219.md`）；零触碰 barrel、`studio_editor_ui`、Batch 30–35 既有文件、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；不宣称六端真机或直接 RTC 可用。
